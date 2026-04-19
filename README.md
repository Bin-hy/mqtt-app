# 鸿蒙 MQTT 温湿度实时监控项目 (MqttReceiver)

欢迎学习并使用 **MqttReceiver**！这是一个基于 **HarmonyOS (ArkTS)** 的实战项目，主要实现了一个 **MQTT 客户端**。
应用能够连接到指定的 MQTT Broker，订阅特定的主题 (Topic)，并实时解析并展示从服务端推送过来的温湿度 JSON 数据。

---

## 1. 项目简介与功能特性

本项目旨在帮助初学者快速掌握 HarmonyOS 下的网络请求、第三方包的引入与使用、ArkUI 页面布局以及数据的持久化存储。

**主要功能：**
1. **MQTT 客户端连接**：支持自定义配置 MQTT Broker 的 IP、端口、Client ID、用户名和密码。
2. **温湿度实时监控**：基于订阅的 Topic，实时获取服务器下发的温湿度数据并展示在仪表盘卡片上。
3. **数据持久化 (Preferences)**：支持将用户在“设置”页面填写的 MQTT 连接配置保存到本地，重启应用后配置不丢失。

---

## 2. 快速上手：如何运行与配置

### 2.1 环境准备
- 安装 **DevEco Studio** (华为官方鸿蒙开发工具)。
- 确保已配置好鸿蒙开发环境，并配置了 Node.js 与 OHPM (OpenHarmony Package Manager) 环境。

### 2.2 环境配置：找不到 ohpm 命令怎么办？
如果在终端执行 `ohpm` 时提示 `command not found`，说明你还没有将 OHPM 添加到系统的环境变量中。
OHPM (OpenHarmony Package Manager) 是随 DevEco Studio 一起安装的。你需要找到它的安装路径并配置环境变量：

**对于 Windows 用户：**
1. 找到 DevEco Studio 的安装目录，通常在类似 `C:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin`。
2. 右键“此电脑” -> “属性” -> “高级系统设置” -> “环境变量”。
3. 在“系统变量”中找到 `Path`，点击“编辑”，然后“新建”，将上述 `bin` 目录路径粘贴进去。
4. 点击确定保存，重新打开命令行终端，输入 `ohpm -v` 测试是否成功。

**对于 macOS 用户：**
1. 找到 OHPM 的路径，通常在 `/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin` 或者你自定义的 SDK 目录下的 `tools/ohpm/bin`。
2. 打开终端，编辑你的 shell 配置文件（例如 `~/.zshrc` 或 `~/.bash_profile`）：
   ```bash
   nano ~/.zshrc
   ```
3. 在文件末尾添加以下内容（请根据你的实际路径修改）：
   ```bash
   export PATH=$PATH:/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin
   ```
4. 保存退出后，执行 `source ~/.zshrc` 使配置生效。
5. 输入 `ohpm -v` 验证是否配置成功。

### 2.3 依赖安装与构建
1. 在 DevEco Studio 中打开本项目。
2. 首次打开时，通常会自动执行同步。如果没有，请点击右上角的 **"Sync and sync project with Gradle files"**。
3. 也可以在终端 (Terminal) 中进入 `entry` 目录手动安装依赖包：
   ```bash
   cd entry
   ohpm install
   ```

### 2.4 运行应用
- 将鸿蒙真机连接到电脑，或在 DevEco Studio 中启动 **Local Emulator** / **Remote Emulator**。
- 点击工具栏的 **"Run"** 绿色三角形按钮 (或按 `Shift + F10`) 将应用安装到设备上。

### 2.5 应用配置与使用
1. **进入设置页面**：打开 App，在首页点击右上角的图标，进入 MQTT 设置页面。
2. **填写 MQTT 参数**：
   - **Broker Address**: 你的服务器 IP (例如: `192.168.1.100` 或 `test.mosquitto.org`)
   - **Port**: 默认为 `1883`
   - **Client ID**: 确保与其它客户端不冲突
   - **Topic**: 你要订阅的主题，例如 `harmonyos/sensor/data`
3. **连接与测试**：保存设置后回到首页，点击底部的 **"连接服务器"** 按钮。
4. **模拟发送数据**：您可以在服务器上使用 Python、Node.js 脚本或 `MQTT.fx` 客户端向刚才配置的 Topic 发送如下格式的 JSON 数据：
   ```json
   {
     "temperature": 26.5,
     "humidity": 45.0
   }
   ```
   发送后，App 的仪表盘将实时更新显示的数值。

---

## 3. 核心知识点与手写指南

如果你希望从零开始，仿照这个项目手写一遍代码，以下是你需要掌握的核心步骤和思路：

### 3.1 包管理与权限配置 (OHPM & module.json5)
鸿蒙使用 `ohpm` 作为包管理工具，类似于前端的 `npm`。
- **安装 MQTT 库**：在你的空项目中执行：
  ```bash
  ohpm install @ohos/mqtt
  ```
  这会在 `entry/oh-package.json5` 中自动添加依赖。
- **配置网络权限**：应用需要联网，必须在 `entry/src/main/module.json5` 中声明权限：
  ```json
  "requestPermissions": [
    { "name": "ohos.permission.INTERNET" }
  ]
  ```

### 3.2 数据持久化 (PreferencesUtil.ets)
使用 `@ohos.data.preferences` 实现轻量级数据的本地存储。
- **思路**：封装一个单例工具类，提供 `saveConfig` 和 `getConfig` 方法。
- **注意点**：需要在 `EntryAbility.ets` 的 `onCreate` 生命周期中调用 `init` 方法进行初始化，传入上下文 (Context)。

### 3.3 MQTT 服务的封装 (MqttService.ets)
这是本项目的核心业务逻辑。为了保证全局只有一个连接，推荐使用**单例模式**。
- **创建客户端**：使用 `MqttAsync.createMqtt()` 方法，传入 url 和 clientId 等。
- **连接与订阅**：调用 `client.connect()`，连接成功后使用 `client.subscribe()` 订阅你的 Topic。
- **接收消息**：使用 `client.messageArrived()` 监听消息。需要注意的是，收到的 `payloadBinary` 是 `ArrayBuffer` 类型，你需要将其遍历转换为 `string`，然后再通过 `JSON.parse` 转换为 ArkTS 的对象 (使用 `interface` 显式声明类型以防编译报错)。

### 3.4 ArkUI 页面开发 (Index.ets & Settings.ets)
使用声明式 UI 框架 **ArkUI** 构建界面。
- **状态驱动**：使用 `@State` 装饰器定义变量 (如 `temperature`、`humidity`、`isConnected`)，当这些变量在回调中被改变时，UI 会自动刷新。
- **路由跳转**：使用 `@ohos.router` 实现页面跳转 (`router.pushUrl()`) 和返回 (`router.back()`)。记得在 `resources/base/profile/main_pages.json` 中注册所有新建的页面。
- **生命周期**：在页面的 `aboutToAppear()` 钩子中，设置 MQTT 的消息回调，并读取持久化的配置数据。

### 3.5 常见构建与排错指令
在开发过程中，你可能会遇到依赖或者构建缓存的问题，可以使用以下命令：
- **清理工程构建缓存**：
  在项目根目录使用 hvigor wrapper 进行清理：
  ```bash
  ./hvigorw clean
  ```
- **重新安装 OHPM 依赖**：
  ```bash
  cd entry
  ohpm clean
  ohpm install
  ```
- **编译排错提示**：ArkTS 是严格强类型的语言，不允许使用 `any` 或 `unknown`。在解析 JSON 时，务必定义好 `interface` 接口并使用 `as Type` 进行断言。此外，ArkTS 限制了动态方法调用如 `Function.apply` 等，在处理 Buffer 转换时需使用传统的 `for` 循环。

---

祝你学习愉快！希望这个实战项目能帮你推开 HarmonyOS 开发的大门！