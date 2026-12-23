import { WidgetSduiRenderer } from '../sdui/SduiTemplates';

const cardStorage = new LocalStorage();
cardStorage.setOrCreate('widgetId', '');
cardStorage.setOrCreate('botId', '');
cardStorage.setOrCreate('nextTriggerText', '');
cardStorage.setOrCreate('template', 'ring_counter');
cardStorage.setOrCreate('title', '加载中');
cardStorage.setOrCreate('preset', 'plum_glass');
cardStorage.setOrCreate('accentColor', '');
cardStorage.setOrCreate('current', 0);
cardStorage.setOrCreate('target', 8);
cardStorage.setOrCreate('unit', '次');
cardStorage.setOrCreate('subtitle', '');
cardStorage.setOrCreate('insight', '');
cardStorage.setOrCreate('trendJson', '[0,0,0,0,0,0,0]');
cardStorage.setOrCreate('actionType', 'increment');
cardStorage.setOrCreate('step', 1);

@Entry(cardStorage)
@Component
struct WidgetCard2x2Page {
  @LocalStorageProp('widgetId') widgetId: string = '';
  @LocalStorageProp('botId') botId: string = '';
  @LocalStorageProp('nextTriggerText') nextTriggerText: string = '';
  @LocalStorageProp('template') template: string = 'ring_counter';
  @LocalStorageProp('title') title: string = '加载中';
  @LocalStorageProp('preset') preset: string = 'plum_glass';
  @LocalStorageProp('accentColor') accentColor: string = '';
  @LocalStorageProp('current') current: number = 0;
  @LocalStorageProp('target') target: number = 8;
  @LocalStorageProp('unit') unit: string = '次';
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
        template: (this.template === 'ring_counter' || this.template === 'quick_metric') ? this.template : 'quick_metric',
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
