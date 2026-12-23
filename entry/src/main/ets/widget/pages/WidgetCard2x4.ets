import { WidgetSduiRenderer } from '../sdui/SduiTemplates';

const cardStorage = new LocalStorage();
cardStorage.setOrCreate('widgetId', '');
cardStorage.setOrCreate('botId', '');
cardStorage.setOrCreate('nextTriggerText', '');
cardStorage.setOrCreate('template', 'trend_bars');
cardStorage.setOrCreate('title', '趋势概览');
cardStorage.setOrCreate('preset', 'midnight_blue');
cardStorage.setOrCreate('accentColor', '');
cardStorage.setOrCreate('current', 0);
cardStorage.setOrCreate('target', 50);
cardStorage.setOrCreate('unit', '页');
cardStorage.setOrCreate('subtitle', '');
cardStorage.setOrCreate('insight', '今天也要保持好状态');
cardStorage.setOrCreate('trendJson', '[0,0,0,0,0,0,0]');
cardStorage.setOrCreate('actionType', 'increment');
cardStorage.setOrCreate('step', 1);

@Entry(cardStorage)
@Component
struct WidgetCard2x4Page {
  @LocalStorageProp('widgetId') widgetId: string = '';
  @LocalStorageProp('botId') botId: string = '';
  @LocalStorageProp('nextTriggerText') nextTriggerText: string = '';
  @LocalStorageProp('template') template: string = 'trend_bars';
  @LocalStorageProp('title') title: string = '趋势概览';
  @LocalStorageProp('preset') preset: string = 'midnight_blue';
  @LocalStorageProp('accentColor') accentColor: string = '';
  @LocalStorageProp('current') current: number = 0;
  @LocalStorageProp('target') target: number = 50;
  @LocalStorageProp('unit') unit: string = '页';
  @LocalStorageProp('subtitle') subtitle: string = '';
  @LocalStorageProp('insight') insight: string = '';
  @LocalStorageProp('trendJson') trendJson: string = '[0,0,0,0,0,0,0]';
  @LocalStorageProp('actionType') actionType: string = 'increment';
  @LocalStorageProp('step') step: number = 1;

  build() {
    Column() {
      WidgetSduiRenderer({
        botId: this.botId,
        nextTriggerText: this.nextTriggerText,
        template: (this.template === 'trend_bars' || this.template === 'brief_insight') ? this.template : 'trend_bars',
        widgetId: this.widgetId,
        title: this.title,
        preset: this.preset,
        accentColor: this.accentColor,
        current: this.current,
        target: this.target,
        unit: this.unit,
        subtitle: this.subtitle,
        insight: this.insight,
        trendJson: this.trendJson,
        actionType: this.actionType,
        step: this.step
      })
    }
    .width('100%')
    .height('100%')
  }
}
