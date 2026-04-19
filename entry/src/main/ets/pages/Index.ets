import router from '@ohos.router';
import { MqttService } from '../utils/MqttService';
import promptAction from '@ohos.promptAction';

@Entry
@Component
struct Index {
  @State temperature: string = '--';
  @State humidity: string = '--';
  @State isConnected: boolean = false;

  aboutToAppear() {
    MqttService.getInstance().setCallback((topic: string, message: string) => {
      console.info(`[Index] Callback triggered for topic: ${topic}, message: ${message}`);
      try {
        // 假设消息是JSON格式，例如：{"temperature": 25.5, "humidity": 60}
        interface SensorData {
          temperature?: number;
          humidity?: number;
        }
        const data = JSON.parse(message) as SensorData;
        if (data.temperature !== undefined) {
          this.temperature = data.temperature.toFixed(1);
        }
        if (data.humidity !== undefined) {
          this.humidity = data.humidity.toFixed(1);
        }
      } catch (e) {
        console.error('Failed to parse MQTT message', message);
      }
    });
  }

  async toggleConnection() {
    if (this.isConnected) {
      await MqttService.getInstance().disconnect();
      this.isConnected = false;
      promptAction.showToast({ message: '已断开连接', duration: 2000 });
    } else {
      const success = await MqttService.getInstance().connect();
      if (success) {
        this.isConnected = true;
        promptAction.showToast({ message: '连接成功', duration: 2000 });
      } else {
        promptAction.showToast({ message: '连接失败，请检查配置', duration: 2000 });
      }
    }
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Text('MQTT 温湿度监控')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333')
        
        Blank()

        Image($r('app.media.startIcon')) // 使用自带的 startIcon 替代设置图标
          .width(28)
          .height(28)
          .onClick(() => {
            router.pushUrl({ url: 'pages/Settings' });
          })
      }
      .width('100%')
      .padding(20)

      // 仪表盘
      Column() {
        Row() {
          Column() {
            Text('温度 (°C)')
              .fontSize(18)
              .fontColor('#666')
              .margin({ bottom: 10 })
            Text(this.temperature)
              .fontSize(48)
              .fontWeight(FontWeight.Bolder)
              .fontColor('#FF5722')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)

          Divider().vertical(true).height(80).color('#E0E0E0')

          Column() {
            Text('湿度 (%)')
              .fontSize(18)
              .fontColor('#666')
              .margin({ bottom: 10 })
            Text(this.humidity)
              .fontSize(48)
              .fontWeight(FontWeight.Bolder)
              .fontColor('#00BCD4')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }
        .width('90%')
        .padding(30)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .shadow({ radius: 10, color: '#1A000000', offsetX: 0, offsetY: 4 })
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)

      // 底部按钮
      Button(this.isConnected ? '断开连接' : '连接服务器', { type: ButtonType.Capsule, stateEffect: true })
        .width('80%')
        .height(50)
        .fontSize(18)
        .backgroundColor(this.isConnected ? '#F44336' : '#4CAF50')
        .margin({ bottom: 40 })
        .onClick(() => {
          this.toggleConnection();
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F7FA')
  }
}