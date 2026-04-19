import { MqttAsync, MqttConnectOptions, MqttClient, MqttMessage } from '@ohos/mqtt';
import { PreferencesUtil } from './PreferencesUtil';

export class MqttService {
  private static instance: MqttService;
  private client: MqttClient | null = null;
  private isConnected: boolean = false;
  private messageCallback: ((topic: string, message: string) => void) | null = null;

  private constructor() {}

  public static getInstance(): MqttService {
    if (!MqttService.instance) {
      MqttService.instance = new MqttService();
    }
    return MqttService.instance;
  }

  public setCallback(callback: (topic: string, message: string) => void) {
    this.messageCallback = callback;
  }

  public async connect(): Promise<boolean> {
    if (this.isConnected && this.client) {
      return true;
    }

    const prefs = PreferencesUtil.getInstance();
    const broker = await prefs.getConfig('broker', 'mqtt://test.mosquitto.org') as string;
    const port = await prefs.getConfig('port', '1883') as string;
    const clientId = await prefs.getConfig('clientId', 'HarmonyOS_Client') as string;
    const username = await prefs.getConfig('username', '') as string;
    const password = await prefs.getConfig('password', '') as string;
    const topic = await prefs.getConfig('topic', '/harmonyos/sensor/data') as string;

    const brokerUrl = broker.includes('://') ? `${broker}:${port}` : `mqtt://${broker}:${port}`;

    try {
      console.info(`[MqttService] try connect...`);

      this.client = MqttAsync.createMqtt({
        url: brokerUrl,
        clientId: clientId,
        persistenceType: 1
      });

      const connectOptions: MqttConnectOptions = {
        connectTimeout: 30,
        keepAliveInterval: 60,
        cleanSession: true
      };

      if (username) {
        connectOptions.userName = username;
      }
      if (password) {
        connectOptions.password = password;
      }

      await this.client.connect(connectOptions);
      this.isConnected = true;
      
      // 订阅主题
      await this.client.subscribe({
        topic: topic,
        qos: 1
      });

      // 设置消息回调
      this.client.messageArrived((err: Error, messageData: MqttMessage) => {
        if (!err) {
          const receivedTopic = messageData.topic;
          const payload = messageData.payloadBinary;
          let messageStr = '';
          if (payload) {
            const uint8Array = new Uint8Array(payload);
            let charArray: string[] = [];
            for (let i = 0; i < uint8Array.length; i++) {
              charArray.push(String.fromCharCode(uint8Array[i]));
            }
            messageStr = charArray.join('');
          } else if (messageData.payload) {
            messageStr = messageData.payload;
          }
          
          console.info(`[MqttService] Received message on topic "${receivedTopic}": ${messageStr}`);
          
          if (this.messageCallback) {
            this.messageCallback(receivedTopic, messageStr);
          }
        }
      });

      return true;
    } catch (e) {
      console.error('MQTT Connect Error', JSON.stringify(e));
      return false;
    }
  }

  public async disconnect() {
    if (this.client && this.isConnected) {
      try {
        await this.client.disconnect();
      } catch (e) {
        console.error('MQTT Disconnect Error', JSON.stringify(e));
      } finally {
        this.isConnected = false;
        this.client = null;
      }
    }
  }
}
