# 鸿蒙 MQTT 温湿度实时监控 App (从 0 到 1 开发指引)

本文档旨在作为 AI（如 Claude/Trae 等）和学生的详细开发指引，详细拆解如何从一个空的 HarmonyOS 应用项目，一步步开发成为支持动态配置、数据持久化存储并能实时接收和解析 MQTT 温湿度数据的 App。

---

## 1. 准备工作与项目初始化

### 1.1 环境检查
- **DevEco Studio**：华为官方 IDE。
- **OHPM**：OpenHarmony Package Manager (包管理器)。
- 确保系统环境变量 `PATH` 中已包含 OHPM 的 `bin` 路径 (如 `/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin`)，可以在终端中运行 `ohpm -v` 来验证。

### 1.2 初始化项目
1. 打开 DevEco Studio，选择 **Create Project** -> **Empty Ability**。
2. 项目命名 (例如 `MqttReceiver`)，选择 **Model**: `Stage`，**Compile API**: `10` 或以上。
3. 创建完成后，你会看到一个基本的 `EntryAbility` 和 `pages/Index.ets`。

---

## 2. 依赖引入与权限配置

要连接外部 MQTT Broker，需要引入华为官方推荐的 MQTT 库并开启网络权限。

### 2.1 引入 `@ohos/mqtt`
在项目根目录下的 `entry` 目录中打开终端，执行：
```bash
cd entry
ohpm install @ohos/mqtt
```
*提示：执行完毕后，`entry/oh-package.json5` 的 `dependencies` 字段中会自动新增 `@ohos/mqtt` 依赖。*

### 2.2 开启网络权限
在 `entry/src/main/module.json5` 中，为应用申请 `INTERNET` 权限：
```json
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.INTERNET"
      }
    ],
    "abilities": [ ... ]
  }
}
```

---

## 3. 本地存储 (持久化配置)

为了不让用户每次打开 App 都重新输入 Broker 地址、账号等信息，我们使用 `@ohos.data.preferences` 进行配置持久化。

### 3.1 创建工具类
在 `entry/src/main/ets/utils` 目录下创建 `PreferencesUtil.ets`：
- 使用**单例模式**封装。
- 包含 `init` (初始化)、`saveConfig` (保存配置)、`getConfig` (读取配置) 等方法。

```typescript
import dataPreferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';

const PREFERENCES_NAME = 'mqtt_config';

export class PreferencesUtil {
  private static instance: PreferencesUtil;
  private preferences: dataPreferences.Preferences | null = null;

  private constructor() {}

  public static getInstance(): PreferencesUtil {
    if (!PreferencesUtil.instance) {
      PreferencesUtil.instance = new PreferencesUtil();
    }
    return PreferencesUtil.instance;
  }

  public async init(context: common.UIAbilityContext) {
    this.preferences = await dataPreferences.getPreferences(context, PREFERENCES_NAME);
  }

  public async saveConfig(key: string, value: string | number | boolean) {
    if (this.preferences) {
      await this.preferences.put(key, value);
      await this.preferences.flush(); // 必须 flush 才能真正写入磁盘
    }
  }

  public async getConfig(key: string, defaultValue: string | number | boolean): Promise<string | number | boolean> {
    if (this.preferences) {
      return await this.preferences.get(key, defaultValue) as string | number | boolean;
    }
    return defaultValue;
  }
}
```

### 3.2 在应用入口初始化
打开 `entry/src/main/ets/entryability/EntryAbility.ets`，在 `onCreate` 钩子中初始化首选项：
```typescript
import { PreferencesUtil } from '../utils/PreferencesUtil';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 初始化首选项实例
    PreferencesUtil.getInstance().init(this.context);
    // ...
  }
}
```

---

## 4. 封装 MQTT 服务

在 `entry/src/main/ets/utils` 下创建 `MqttService.ets`。同样使用单例模式，避免多处实例化导致连接冲突。

### 4.1 核心步骤与避坑点
1. **连接与配置**：从 `PreferencesUtil` 获取参数，拼装成 `mqtt://host:port`，然后调用 `MqttAsync.createMqtt` 生成 `MqttClient`，调用 `connect()`。
2. **订阅主题**：调用 `subscribe()`。
3. **消息监听**：调用 `messageArrived` 方法获取消息数据。
   - **重点提示 (避坑)**：ArkTS 严格限制了动态调用 (如 `Function.apply`) 和 `any` 类型。不能使用 `String.fromCharCode.apply` 将 `ArrayBuffer` 转为字符串，**必须使用显式的 `for` 循环遍历** 并通过 `charArray.join('')` 拼接。

### 4.2 MqttService.ets 代码骨架
```typescript
import { MqttAsync, MqttConnectOptions, MqttClient, MqttMessage } from '@ohos/mqtt';
import { PreferencesUtil } from './PreferencesUtil';

export class MqttService {
  private static instance: MqttService;
  private client: MqttClient | null = null;
  public isConnected: boolean = false;
  private messageCallback: ((topic: string, message: string) => void) | null = null;

  // ... 单例获取 ...

  public setCallback(callback: (topic: string, message: string) => void) {
    this.messageCallback = callback;
  }

  public async connect(): Promise<boolean> {
    // 1. 读取配置
    const prefs = PreferencesUtil.getInstance();
    const broker = await prefs.getConfig('broker', 'mqtt://test.mosquitto.org') as string;
    const port = await prefs.getConfig('port', '1883') as string;
    // ...

    // 2. 创建 Client 并连接
    this.client = MqttAsync.createMqtt({ url: `mqtt://${broker}:${port}`, clientId: 'clientId', persistenceType: 1 });
    await this.client.connect({ connectTimeout: 30, keepAliveInterval: 60, cleanSession: true });
    
    // 3. 订阅并监听
    await this.client.subscribe({ topic: 'your/topic', qos: 1 });
    
    this.client.messageArrived((err: Error, messageData: MqttMessage) => {
      if (!err) {
        // ArkTS 标准方式解析 Buffer
        const payload = messageData.payloadBinary;
        let messageStr = '';
        if (payload) {
          const uint8Array = new Uint8Array(payload);
          let charArray: string[] = [];
          for (let i = 0; i < uint8Array.length; i++) {
            charArray.push(String.fromCharCode(uint8Array[i]));
          }
          messageStr = charArray.join('');
        }
        // 触发回调并打印日志
        console.info(`[MqttService] Received: ${messageStr}`);
        if (this.messageCallback) this.messageCallback(messageData.topic, messageStr);
      }
    });
    return true;
  }
}
```

---

## 5. UI 页面开发 (ArkUI)

### 5.1 设置页面 (Settings.ets)
创建 `entry/src/main/ets/pages/Settings.ets`。
- 使用 `@State` 装饰器绑定各个配置项的变量。
- 在 `aboutToAppear` 生命周期中读取旧配置。
- 布局上使用 `TextInput` 让用户修改参数，最后点击“保存”时调用 `PreferencesUtil.saveConfig()`，然后通过 `router.back()` 返回上一页。

**注意注册路由**：在 `entry/src/main/resources/base/profile/main_pages.json` 的 `src` 数组中添加 `"pages/Settings"`。

### 5.2 首页温湿度大屏 (Index.ets)
修改 `entry/src/main/ets/pages/Index.ets`。
- **状态变量**：`@State temperature: string = '--'` 等。
- **生命周期**：在 `aboutToAppear` 中调用 `MqttService.getInstance().setCallback()`，解析收到的 JSON。
   - **避坑点**：ArkTS 中 `JSON.parse` 不能直接隐式当做 `any`。必须定义一个 `interface` 接口结构，并用 `as Type` 断言：
     ```typescript
     interface SensorData { temperature?: number; humidity?: number; }
     const data = JSON.parse(message) as SensorData;
     ```
- **UI 布局**：使用 `Column` 和 `Row` 组合卡片式仪表盘，底部加上一个按钮触发连接与断开。
- **页面跳转**：右上角增加图标，点击触发 `router.pushUrl({ url: 'pages/Settings' })`。

---

## 6. 常见构建报错与调试指令

如果在开发中遇到问题，参考以下常用命令和错误处理：

1. **OHPM 依赖无法找到**：
   ```bash
   cd entry
   ohpm clean
   ohpm install
   ```
2. **hvigor 构建缓存问题**：
   在根目录下执行清理命令：
   ```bash
   ./hvigorw clean
   ```
3. **ArkTS 编译错误 (`arkts-no-any-unknown` / `arkts-no-func-apply-call`)**：
   - 这是因为鸿蒙的 ArkTS 相比传统的 TS，更加强调**静态类型安全**。
   - 不要用 `any` 或者 `unknown`，必须定义 interface。
   - 不要用 `Function.prototype.apply/call/bind`，尤其是处理 Array/Buffer 转换时，老老实实写 `for` 循环即可。
4. **日志查看**：
   可以通过 `console.info()` 打印日志，在 DevEco Studio 底部的 **HiLog** 面板，输入对应的 `Tag`（例如 `[MqttService]`）进行过滤查看，这对排查收发的数据包极为有效。

---
至此，一个从 0 构建的鸿蒙 MQTT 温湿度实时接收客户端就开发完成了！
