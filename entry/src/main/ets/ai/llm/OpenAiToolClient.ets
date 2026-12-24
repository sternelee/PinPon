import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { buildOpenAiTools, buildSystemPrompt, PromptContext } from '../prompt/WidgetPromptAndTools';
import { ToolCallExecutor, PermissionCardData } from '../tools/ToolCallExecutor';
import { WidgetDsl } from '../../widget/model/WidgetDsl';

const TAG = 'OpenAiToolClient';
const DOMAIN = 0x0F04;
const MAX_TOOL_ROUNDS = 4;

export interface LlmConfig {
  baseUrl: string; // 如 https://api.deepseek.com/v1
  apiKey: string;
  model: string;   // 如 deepseek-chat / qwen-plus / gpt-4o-mini
}

export class ToolCallItem {
  index: number = 0;
  id: string = '';
  name: string = '';
  argumentsJson: string = '';
  notifiedStart: boolean = false;
}

export class ChatMessage {
  role: string = '';
  content: string = '';
  toolCalls: ToolCallItem[] = [];
  toolCallId: string = '';

  static user(text: string): ChatMessage {
    const m = new ChatMessage();
    m.role = 'user';
    m.content = text;
    return m;
  }

  static assistant(content: string, toolCalls: ToolCallItem[]): ChatMessage {
    const m = new ChatMessage();
    m.role = 'assistant';
    m.content = content;
    m.toolCalls = toolCalls;
    return m;
  }

  static tool(toolCallId: string, content: string): ChatMessage {
    const m = new ChatMessage();
    m.role = 'tool';
    m.toolCallId = toolCallId;
    m.content = content;
    return m;
  }

  toWireObject(): Record<string, Object> {
    const obj: Record<string, Object> = {
      'role': this.role,
      'content': this.content
    };
    if (this.toolCallId.length > 0) {
      obj['tool_call_id'] = this.toolCallId;
    }
    if (this.toolCalls.length > 0) {
      const calls: Record<string, Object>[] = [];
      for (let i = 0; i < this.toolCalls.length; i++) {
        const tc = this.toolCalls[i];
        const fn: Record<string, Object> = {
          'name': tc.name,
          'arguments': tc.argumentsJson.length > 0 ? tc.argumentsJson : '{}'
        };
        calls.push({
          'id': tc.id.length > 0 ? tc.id : `call_${tc.index}`,
          'type': 'function',
          'function': fn
        } as Record<string, Object>);
      }
      obj['tool_calls'] = calls;
    }
    return obj;
  }
}

export interface AgentCallbacks {
  // Tool Call 首个增量到达（JSON 尚未闭合）的瞬间触发，用于立即切入 Thinking 粒子动效
  onToolCallStart: (toolName: string) => void;
  // 普通文本流式输出
  onContentDelta: (text: string) => void;
  // 思考过程流式输出（reasoning_content 的内容本身，供 UI 显示 Thinking 详情）
  onReasoningDelta: (text: string) => void;
  // 某个工具执行完落库（UI 可在这里把卡片预览插进对话流）
  onToolExecuted: (resultWidget: WidgetDsl | null, permCard: PermissionCardData | null, hint: string) => void;
}

export class AgentRunResult {
  finalReply: string = '';
  widgets: WidgetDsl[] = [];
  permissionCards: PermissionCardData[] = [];
  toolCallCount: number = 0;
}

interface StreamHandler {
  onText: (delta: string) => void;
  onReasoning: () => void;
  onReasoningText: (delta: string) => void;
  onToolChunk: (items: ToolCallItem[]) => void;
}

function resolveEndpoint(baseUrl: string): string {
  let url = baseUrl.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (url.endsWith('/chat/completions')) {
    return url;
  }
  if (url.endsWith('/v1') || url.endsWith('/v3') || url.endsWith('/v1beta') || url.endsWith('/openai')) {
    return `${url}/chat/completions`;
  }
  return `${url}/v1/chat/completions`;
}

function upsertWidget(list: WidgetDsl[], item: WidgetDsl): void {
  for (let i = 0; i < list.length; i++) {
    if (list[i].widgetId === item.widgetId) {
      list[i] = item;
      return;
    }
  }
  list.push(item);
}

/**
 * 非流式与流式统一：仅使用 requestInStream + SSE 解析，兼容 OpenAI / DeepSeek / 通义千问 / Gemini OpenAI 端点。
 */
let cachedTools: Object[] | null = null;

function toolsOnce(): Object[] {
  if (cachedTools === null) {
    cachedTools = buildOpenAiTools();
  }
  return cachedTools;
}

export class OpenAiToolClient {
  /**
   * 执行一轮用户输入的完整 Agent 闭环（模型流式输出 -> 增量捕获 Tool Call -> 本地执行 -> 回喂模型总结）。
   */
  static async runAgent(
    config: LlmConfig,
    appContext: common.Context,
    history: ChatMessage[],
    userText: string,
    promptCtx: PromptContext,
    callbacks: AgentCallbacks
  ): Promise<AgentRunResult> {
    const runResult = new AgentRunResult();
    const messages: ChatMessage[] = [];
    const sys = new ChatMessage();
    sys.role = 'system';
    sys.content = buildSystemPrompt(promptCtx);
    messages.push(sys);
    for (let i = 0; i < history.length; i++) {
      messages.push(history[i]);
    }
    messages.push(ChatMessage.user(userText));

    let lastStreamed = '';
    for (let round = 0; round < MAX_TOOL_ROUNDS; round++) {
      let streamedText = '';
      const toolMap: ToolCallItem[] = [];

      let reasoningNotified = false;
      const handlerObj: StreamHandler = {
        onText: (delta: string) => {
          streamedText += delta;
          lastStreamed = streamedText;
          callbacks.onContentDelta(delta);
        },
        onReasoning: () => {
          if (!reasoningNotified) {
            reasoningNotified = true;
            callbacks.onToolCallStart('reasoning');
          }
        },
        onReasoningText: (delta: string) => {
          callbacks.onReasoningDelta(delta);
        },
        onToolChunk: (items: ToolCallItem[]) => {
          for (let i = 0; i < items.length; i++) {
            const incoming = items[i];
            let target: ToolCallItem | null = null;
            for (let j = 0; j < toolMap.length; j++) {
              if (toolMap[j].index === incoming.index) {
                target = toolMap[j];
                break;
              }
            }
            if (target === null) {
              target = new ToolCallItem();
              target.index = incoming.index;
              target.id = incoming.id;
              toolMap.push(target);
            }
            if (incoming.id.length > 0) {
              target.id = incoming.id;
            }
            if (incoming.name.length > 0 && target.name.length === 0) {
              target.name = incoming.name;
            }
            if (incoming.argumentsJson.length > 0) {
              target.argumentsJson += incoming.argumentsJson;
            }
            // 关键：首个 tool_call 分片到达、JSON 还没闭合时立即通知前端进 Thinking
            if (!target.notifiedStart && (target.name.length > 0 || target.argumentsJson.length > 0)) {
              target.notifiedStart = true;
              callbacks.onToolCallStart(target.name);
            }
          }
        }
      };
      await OpenAiToolClient.streamOnce(config, messages, handlerObj);

      // 按 index 排序，保证多工具顺序稳定；并归一化 id，保证 assistant.tool_calls 与 role:'tool' 的 tool_call_id 一致
      toolMap.sort((a: ToolCallItem, b: ToolCallItem) => a.index - b.index);
      for (let i = 0; i < toolMap.length; i++) {
        if (toolMap[i].id.length === 0) {
          toolMap[i].id = `call_${toolMap[i].index}`;
        }
      }

      if (toolMap.length === 0) {
        runResult.finalReply = streamedText;
        return runResult;
      }

      // 组装 assistant(tool_calls) + N 个 role:'tool' 消息，进入下一轮请求
      messages.push(ChatMessage.assistant(streamedText, toolMap));
      for (let i = 0; i < toolMap.length; i++) {
        const tc = toolMap[i];
        let safeArgs = tc.argumentsJson.trim();
        if (safeArgs.length === 0) {
          safeArgs = '{}';
        }
        const exec = await ToolCallExecutor.execute(
          appContext, tc.id, tc.name, safeArgs, promptCtx.grantedPermissions
        );
        runResult.toolCallCount++;
        if (exec.widget !== null) {
          upsertWidget(runResult.widgets, exec.widget);
        }
        if (exec.permRequest !== null) {
          runResult.permissionCards.push(exec.permRequest);
        }
        callbacks.onToolExecuted(exec.widget, exec.permRequest, exec.statusHint);
        messages.push(ChatMessage.tool(tc.id, exec.modelContent));
      }
    }
    runResult.finalReply = lastStreamed.length > 0 ? lastStreamed : '已帮你处理好卡片，看看预览效果吧～';
    return runResult;
  }

  /**
   * 单次 SSE 流式请求。注意 requestInStream 在收到响应头时就 resolve，
   * 必须等 'dataEnd' 事件才代表正文流结束。
   */
  private static streamOnce(config: LlmConfig, messages: ChatMessage[], handler: StreamHandler): Promise<void> {
    return new Promise<void>((resolve, reject) => {
      const req = http.createHttp();
      const decoder = util.TextDecoder.create('utf-8');
      let lineBuffer = '';
      let rawBody = '';
      let statusCode = 200;
      let settled = false;
      let sawToolCall = false;

      const toolItems: ToolCallItem[] = [];
      const startedAt = Date.now();
      let idleTimer = -1;
      const armIdleWatchdog = (): void => {
        if (idleTimer !== -1) {
          clearTimeout(idleTimer);
        }
        idleTimer = setTimeout(() => {
          if (!settled) {
            finish(new Error('模型响应空闲超时（90s 无数据）'));
          }
        }, 90000);
      };
      const hardTimer = setTimeout(() => {
        if (!settled) {
          finish(new Error('模型响应总时长超限（300s）'));
        }
      }, 300000);

      const cleanup = (): void => {
        if (idleTimer !== -1) {
          clearTimeout(idleTimer);
          idleTimer = -1;
        }
        clearTimeout(hardTimer);
        try {
          req.off('dataReceive');
          req.off('dataEnd');
          req.off('headersReceive');
          req.destroy();
        } catch (e) {
          // ignore cleanup error
        }
      };

      const finish = (err: Error | null): void => {
        if (settled) {
          return;
        }
        settled = true;
        cleanup();
        if (err !== null) {
          reject(err);
        } else {
          resolve();
        }
      };

      const handleLine = (line: string): void => {
        const trimmed = line.trim();
        if (trimmed.length === 0 || trimmed.startsWith(':') || !trimmed.startsWith('data:')) {
          return;
        }
        const payload = trimmed.substring(5).trim();
        if (payload === '[DONE]' || payload.length === 0) {
          return;
        }
        try {
          const obj = JSON.parse(payload) as Record<string, Object>;
          if (obj === null || typeof obj !== 'object') {
            return;
          }
          // 部分平台错误信息直接塞在流里
          if (obj['error'] !== undefined && obj['choices'] === undefined) {
            finish(new Error(payload.substring(0, 200)));
            return;
          }
          const choices = obj['choices'];
          if (!Array.isArray(choices) || choices.length === 0) {
            return;
          }
          const first = choices[0] as Record<string, Object>;
          const delta = first['delta'] as Record<string, Object>;
          if (delta === undefined || delta === null) {
            return;
          }
          // reasoning 模型（DeepSeek/本地推理模型）会先吐 reasoning_content，再出 tool_calls；
          // 首个思考分片到达就通知 UI 切 Thinking，避免 1–2 秒的静止空窗
          if (typeof delta['reasoning_content'] === 'string' && (delta['reasoning_content'] as string).length > 0) {
            handler.onReasoning();
            handler.onReasoningText(delta['reasoning_content'] as string);
          }
          if (typeof delta['content'] === 'string' && (delta['content'] as string).length > 0) {
            handler.onText(delta['content'] as string);
          }
          const tcs = delta['tool_calls'];
          if (Array.isArray(tcs) && tcs.length > 0) {
            sawToolCall = true;
            toolItems.length = 0;
            const arr = tcs as Object[];
            for (let i = 0; i < arr.length; i++) {
              const item = new ToolCallItem();
              const rec = arr[i] as Record<string, Object>;
              item.index = typeof rec['index'] === 'number' ? rec['index'] as number : i;
              if (typeof rec['id'] === 'string') {
                item.id = rec['id'] as string;
              }
              const fn = rec['function'] as Record<string, Object>;
              if (fn !== undefined && fn !== null) {
                if (typeof fn['name'] === 'string') {
                  item.name = fn['name'] as string;
                }
                if (typeof fn['arguments'] === 'string') {
                  item.argumentsJson = fn['arguments'] as string;
                }
              }
              toolItems.push(item);
            }
            handler.onToolChunk(toolItems);
          }
        } catch (e) {
          // 忽略单个不完整分片，下一个 SSE data 行继续
        }
      };

      // 注意：headersReceive 回调返回的是 HTTP 响应头键值，不含状态码；状态码只来自 requestInStream 的 Promise 返回值
      req.on('headersReceive', (headers: Object) => {
        hilog.info(DOMAIN, TAG, 'headers: %{public}s', JSON.stringify(headers).substring(0, 200));
      });

      req.on('dataReceive', (buf: ArrayBuffer) => {
        if (settled) {
          return;
        }
        armIdleWatchdog();
        const text = decoder.decodeToString(new Uint8Array(buf), { stream: true });
        rawBody += text;
        if (rawBody.length > 200000) {
          rawBody = rawBody.substring(rawBody.length - 200000);
        }
        lineBuffer += text;
        const lines = lineBuffer.split('\n');
        lineBuffer = lines.pop() ?? '';
        for (let i = 0; i < lines.length; i++) {
          if (settled) {
            break;
          }
          handleLine(lines[i]);
        }
      });

      req.on('dataEnd', () => {
        if (settled) {
          return;
        }
        // 冲刷解码器与最后一行（兼容末尾无换行的实现）
        const tail = decoder.decodeToString(new Uint8Array(0), { stream: false });
        if (tail.length > 0 || lineBuffer.length > 0) {
          handleLine(tail + lineBuffer);
        }
        if (settled) {
          return;
        }
        if (statusCode >= 400) {
          finish(new Error(`HTTP ${statusCode}: ${rawBody.substring(0, 180)}`));
        } else if (!sawToolCall && rawBody.trim().startsWith('{')) {
          // 非流式兜底：部分网关忽略 stream:true 直接返回完整 JSON
          try {
            const obj = JSON.parse(rawBody) as Record<string, Object>;
            // 部分网关用 HTTP 200 返回 {"error": {...}}
            if (obj['error'] !== undefined && obj['choices'] === undefined) {
              finish(new Error(rawBody.substring(0, 200)));
              return;
            }
            const choices = obj['choices'] as Object[];
            if (Array.isArray(choices) && choices.length > 0) {
              const msg = (choices[0] as Record<string, Object>)['message'] as Record<string, Object>;
              if (typeof msg['content'] === 'string') {
                handler.onText(msg['content'] as string);
              }
            }
          } catch (e) {
            // 保持已流出的文本即可
          }
          finish(null);
        } else {
          finish(null);
        }
      });

      const header: Record<string, string> = {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${config.apiKey}`
      };
      const wireMessages: Record<string, Object>[] = [];
      for (let i = 0; i < messages.length; i++) {
        wireMessages.push(messages[i].toWireObject());
      }
      const body: Record<string, Object> = {
        'model': config.model,
        'messages': wireMessages,
        'tools': toolsOnce(),
        'tool_choice': 'auto',
        'stream': true,
        'temperature': 0.4
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: header,
        extraData: JSON.stringify(body),
        connectTimeout: 30000,
        readTimeout: 90000
      };

      armIdleWatchdog();
      req.requestInStream(resolveEndpoint(config.baseUrl), options)
        .then((code: number) => {
          statusCode = code;
          hilog.info(DOMAIN, TAG, 'stream started status=%{public}d', code);
          // 状态码只在 Promise 返回值里；4xx/5xx 时 body 会随后以 dataReceive 到达，交给 dataEnd 统一带 rawBody 报错
        })
        .catch((err: Error) => {
          const be = err as BusinessError;
          finish(new Error(be.code !== undefined ? `网络请求失败(${be.code}): ${be.message}` : (err.message || '网络请求失败')));
        });
    });
  }
}
