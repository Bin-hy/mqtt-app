import router from '@ohos.router';
import { PreferencesUtil } from '../utils/PreferencesUtil';
import promptAction from '@ohos.promptAction';

@Entry
@Component
struct Settings {
  @State broker: string = 'mqtt://test.mosquitto.org';
  @State port: string = '1883';
  @State clientId: string = 'HarmonyOS_Client';
  @State username: string = '';
  @State password: string = '';
  @State topic: string = 'harmonyos/sensor/data';

  async aboutToAppear() {
    const prefs = PreferencesUtil.getInstance();
    this.broker = await prefs.getConfig('broker', 'mqtt://test.mosquitto.org') as string;
    this.port = await prefs.getConfig('port', '1883') as string;
    this.clientId = await prefs.getConfig('clientId', 'HarmonyOS_Client') as string;
    this.username = await prefs.getConfig('username', '') as string;
    this.password = await prefs.getConfig('password', '') as string;
    this.topic = await prefs.getConfig('topic', 'harmonyos/sensor/data') as string;
  }

  async saveSettings() {
    const prefs = PreferencesUtil.getInstance();
    await prefs.saveConfig('broker', this.broker);
    await prefs.saveConfig('port', this.port);
    await prefs.saveConfig('clientId', this.clientId);
    await prefs.saveConfig('username', this.username);
    await prefs.saveConfig('password', this.password);
    await prefs.saveConfig('topic', this.topic);
    
    promptAction.showToast({ message: '保存成功', duration: 2000 });
    router.back();
  }

  build() {
    Column() {
      Row() {
          Image($r('app.media.startIcon')) // Placeholder for back icon if needed
          .width(24)
          .height(24)
          .margin({ right: 10 })
          .onClick(() => {
            router.back();
          })
          .visibility(Visibility.Hidden) // Hidden just using it for layout
        Text('MQTT 设置')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
      }
      .width('100%')
      .padding(20)
      .justifyContent(FlexAlign.Start)

      Scroll() {
        Column({ space: 15 }) {
          TextInput({ placeholder: 'Broker Address', text: this.broker })
            .onChange((value: string) => this.broker = value)
            .type(InputType.Normal)
          
          TextInput({ placeholder: 'Port', text: this.port })
            .onChange((value: string) => this.port = value)
            .type(InputType.Number)

          TextInput({ placeholder: 'Client ID', text: this.clientId })
            .onChange((value: string) => this.clientId = value)
            .type(InputType.Normal)

          TextInput({ placeholder: 'Username', text: this.username })
            .onChange((value: string) => this.username = value)
            .type(InputType.Normal)

          TextInput({ placeholder: 'Password', text: this.password })
            .onChange((value: string) => this.password = value)
            .type(InputType.Password)

          TextInput({ placeholder: 'Topic', text: this.topic })
            .onChange((value: string) => this.topic = value)
            .type(InputType.Normal)

          Button('保存并返回', { type: ButtonType.Capsule, stateEffect: true })
            .width('100%')
            .height(50)
            .margin({ top: 20 })
            .onClick(() => {
              this.saveSettings();
            })
        }
        .padding({ left: 20, right: 20, bottom: 20 })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F3F5')
  }
}
