import { WidgetSduiRenderer } from '../sdui/SduiTemplates';

const cardStorage = new LocalStorage();
cardStorage.setOrCreate('widgetId', '');
cardStorage.setOrCreate('botId', '');
cardStorage.setOrCreate('nextTriggerText', '');
cardStorage.setOrCreate('title', '今日手帐');
cardStorage.setOrCreate('preset', 'sunset_paper');
cardStorage.setOrCreate('accentColor', '#D48B1C');
cardStorage.setOrCreate('current', 1);
cardStorage.setOrCreate('target', 5);
cardStorage.setOrCreate('unit', '件');
cardStorage.setOrCreate('subtitle', '');
cardStorage.setOrCreate('insight', '');
cardStorage.setOrCreate('trendJson', '[0,0,0,0,0,0,0]');
cardStorage.setOrCreate('actionType', 'increment');
cardStorage.setOrCreate('step', 1);
cardStorage.setOrCreate('tasksJson', '');
cardStorage.setOrCreate('weatherTitle', '晴天');
cardStorage.setOrCreate('weatherIcon', 'sun');
cardStorage.setOrCreate('leadText', '今天是');
cardStorage.setOrCreate('planText', '还有：');
cardStorage.setOrCreate('laterText', '别忘了：');
cardStorage.setOrCreate('template', 'journal_sticker');
cardStorage.setOrCreate('photoUri', '');
cardStorage.setOrCreate('photoFrame', 'polaroid');
cardStorage.setOrCreate('imageZoom', 1.0);
cardStorage.setOrCreate('imageFit', 'cover');
cardStorage.setOrCreate('customSpecJson', '');
cardStorage.setOrCreate('stickerSpecJson', '');
cardStorage.setOrCreate('motionType', 'auto');
cardStorage.setOrCreate('cardSize', '2x2');
cardStorage.setOrCreate('particleType', 'none');

/**
 * PinCat 手帐专属桌面卡片入口（支持 2*2 与 2*4 尺寸，内部按容器宽高比自适应窄版/宽版手帐排版）
 */
@Entry(cardStorage)
@Component
struct WidgetCardJournalPage {
  @LocalStorageProp('widgetId') widgetId: string = '';
  @LocalStorageProp('botId') botId: string = '';
  @LocalStorageProp('nextTriggerText') nextTriggerText: string = '';
  @LocalStorageProp('title') title: string = '今日手帐';
  @LocalStorageProp('preset') preset: string = 'sunset_paper';
  @LocalStorageProp('accentColor') accentColor: string = '';
  @LocalStorageProp('current') current: number = 1;
  @LocalStorageProp('target') target: number = 5;
  @LocalStorageProp('unit') unit: string = '件';
  @LocalStorageProp('subtitle') subtitle: string = '';
  @LocalStorageProp('insight') insight: string = '';
  @LocalStorageProp('trendJson') trendJson: string = '[0,0,0,0,0,0,0]';
  @LocalStorageProp('actionType') actionType: string = 'increment';
  @LocalStorageProp('step') step: number = 1;
  @LocalStorageProp('tasksJson') tasksJson: string = '';
  @LocalStorageProp('weatherTitle') weatherTitle: string = '晴天';
  @LocalStorageProp('weatherIcon') weatherIcon: string = 'sun';
  @LocalStorageProp('leadText') leadText: string = '今天是';
  @LocalStorageProp('planText') planText: string = '还有：';
  @LocalStorageProp('laterText') laterText: string = '别忘了：';
  @LocalStorageProp('template') template: string = 'journal_sticker';
  @LocalStorageProp('photoUri') photoUri: string = '';
  @LocalStorageProp('photoFrame') photoFrame: string = 'polaroid';
  @LocalStorageProp('imageZoom') imageZoom: number = 1.0;
  @LocalStorageProp('imageFit') imageFit: string = 'cover';
  @LocalStorageProp('customSpecJson') customSpecJson: string = '';
  @LocalStorageProp('stickerSpecJson') stickerSpecJson: string = '';
  @LocalStorageProp('motionType') motionType: string = 'auto';
  @LocalStorageProp('cardSize') cardSize: string = '2x2';
  @LocalStorageProp('particleType') particleType: string = 'none';


  build() {
    Column() {
      WidgetSduiRenderer({
        botId: this.botId,
        nextTriggerText: this.nextTriggerText,
        template: this.template,
        widgetId: this.widgetId,
        title: this.title,
        preset: this.preset === '' ? 'sunset_paper' : this.preset,
        accentColor: this.accentColor,
        current: this.current,
        target: this.target,
        unit: this.unit,
        subtitle: this.subtitle,
        insight: this.insight,
        trendJson: this.trendJson,
        actionType: this.actionType,
        step: this.step,
        tasksJson: this.tasksJson,
        weatherTitle: this.weatherTitle,
        weatherIcon: this.weatherIcon,
        leadText: this.leadText,
        planText: this.planText,
        laterText: this.laterText,
        photoUri: this.photoUri,
        photoFrame: this.photoFrame,
        imageZoom: this.imageZoom,
        imageFit: this.imageFit,
        customSpecJson: this.customSpecJson,
        stickerSpecJson: this.stickerSpecJson,
        motionType: this.motionType,
        cardSize: this.cardSize,
        particleType: this.particleType
      })
    }
    .width('100%')
    .height('100%')
  }
}
