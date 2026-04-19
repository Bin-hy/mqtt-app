# 温湿度采集 + OLED 显示 + MQTT 上报 —— 开发教程

> 目标平台：HiHope NearLink DK3863（WS63，LiteOS-M，OpenHarmony）  
> 传感器：AHT20（I²C 温湿度）  
> 显示屏：SSD1306 OLED 128×64  
> 通信协议：MQTT（Paho MQTT Client-C）

---

## 一、项目目标

```
上电启动
  │
  ├─ 初始化 I²C → AHT20 校准 → OLED 显示占位符
  │
  ├─ 连接 WiFi 热点
  │
  ├─ 连接 MQTT Broker
  │
  └─ 循环（每秒）
        ├─ 读取温湿度
        ├─ 刷新 OLED 屏幕
        └─ 发布 JSON 到 MQTT Topic
```

---

## 二、硬件连接

AHT20 和 SSD1306 **共用同一组 I²C 总线**，只需要连接一次：

| 开发板引脚 | 信号 | 外设 |
|---|---|---|
| GPIO-15 | I²C1 SDA | AHT20 SDA、OLED SDA |
| GPIO-16 | I²C1 SCL | AHT20 SCL、OLED SCL |
| 3.3V | 电源 | AHT20 VCC、OLED VCC |
| GND | 地 | AHT20 GND、OLED GND |

> **重点**：两个设备挂在同一条 I²C 总线上，靠从机地址区分。  
> AHT20 地址 = `0x38`，SSD1306 地址 = `0x3C`，互不冲突。

---

## 三、文件结构

```
applications/sample/wifi-iot/app/
├── BUILD.gn                          ← 【修改】启用本模块
├── paho_mqtt/                        ← MQTT 库（已有，不修改）
│   ├── MQTTPacket/src/
│   └── MQTTClient-C/src/
├── 14_easy_wifi/src/                 ← WiFi 连接库（已有，不修改）
│   └── wifi_connecter.c / wifi_starter.c
└── 419_mqtt_sensor/                  ← 【新建】本课程模块
    ├── BUILD.gn                      ← 【新建】编译脚本
    ├── mqtt_sensor_demo.c            ← 【新建】主程序（核心）
    ├── aht20.c / aht20.h             ← 【复制自 04_mqtt_sensor】传感器驱动
    ├── hal_iot_gpio_ex.c             ← 【复制自 04_mqtt_sensor】GPIO 适配层
    ├── iot_gpio_ex.h                 ← 【复制自 04_mqtt_sensor】GPIO 扩展头文件
    ├── oled_ssd1306.c / .h           ← 【复制自 12_oled/src】OLED 驱动
    └── oled_fonts.h                  ← 【复制自 12_oled/src】字库

device/soc/hisilicon/ws63v100/sdk/
├── build/config/target_config/ws63/config.py   ← 【修改】注册组件
└── libs_url/ws63/cmake/ohos.cmake              ← 【修改】链接组件
```

---

## 四、开发步骤

### 步骤 1：创建模块目录

在 `applications/sample/wifi-iot/app/` 下新建目录：

```
419_mqtt_sensor/
```

> **知识点**：OpenHarmony 中每个功能模块是一个独立目录，包含源码和 `BUILD.gn` 编译脚本。

---

### 步骤 2：复制驱动文件

从现有样例中复制可复用的驱动，**不要修改**这些文件：

```bash
# 复制 AHT20 温湿度传感器驱动
cp 04_mqtt_sensor/aht20.c        419_mqtt_sensor/
cp 04_mqtt_sensor/aht20.h        419_mqtt_sensor/
cp 04_mqtt_sensor/hal_iot_gpio_ex.c  419_mqtt_sensor/
cp 04_mqtt_sensor/iot_gpio_ex.h  419_mqtt_sensor/

# 复制 OLED 显示驱动
cp 12_oled/src/oled_ssd1306.c    419_mqtt_sensor/
cp 12_oled/src/oled_ssd1306.h    419_mqtt_sensor/
cp 12_oled/src/oled_fonts.h      419_mqtt_sensor/
```

> **知识点**：驱动复用是嵌入式开发的常见做法，通过 I²C 地址区分不同设备，同一套 I²C 初始化代码可服务多个外设。

---

### 步骤 3：修改 OLED 驱动（去除重复初始化）

由于 OLED 原始驱动 `OledInit()` 内部会重复初始化 I²C，而我们的主程序已经初始化过了，需要删掉 `oled_ssd1306.c` 中的 I²C 初始化部分：

**找到并删除以下代码**（位于 `OledInit()` 函数内）：

```c
// 删除这几行 ↓
IoTGpioInit(1);
IoSetFunc(IOT_IO_NAME_GPIO_15, IOT_IO_FUNC_GPIO_15_I2C1_SDA);
IoSetFunc(IOT_IO_NAME_GPIO_16, IOT_IO_FUNC_GPIO_16_I2C1_SCL);
IoTI2cInit(OLED_I2C_IDX, OLED_I2C_BAUDRATE);
```

> **知识点**：当多个外设共享同一 I²C 总线时，I²C 只需初始化一次。重复调用 `IoTI2cInit()` 虽然通常不会崩溃，但属于冗余操作，应养成良好习惯。

---

### 步骤 4：编写编译脚本 BUILD.gn

新建 `419_mqtt_sensor/BUILD.gn`：

```gn
static_library("mqtt_sensor_419") {
  cflags = [
    "-Wno-sign-compare",
    "-Wno-unused-parameter",
  ]

  defines = [
    "MQTT_TASK",                                    # Paho MQTT 使用线程模式
    "MQTTCLIENT_PLATFORM_HEADER=mqtt_ohos.h",       # 指定 OHOS 适配头文件
    "CMSIS",                                        # 使用 CMSIS RTOS API
  ]

  sources = [
    "aht20.c",           # AHT20 传感器驱动
    "hal_iot_gpio_ex.c", # GPIO 适配层
    "oled_ssd1306.c",    # OLED 驱动
    "mqtt_sensor_demo.c",# 主程序
  ]

  include_dirs = [
    "//commonlibrary/utils_lite/include",
    "//kernel/liteos_m/kal/cmsis",
    "//base/iothardware/peripheral/interfaces/inner_api",
    "//device/soc/hisilicon/ws63v100/sdk/drivers/chips/ws63/rom/drivers/chips/ws63/porting/pinctrl",
    "//applications/sample/wifi-iot/app/paho_mqtt/MQTTPacket/src",
    "//applications/sample/wifi-iot/app/paho_mqtt/MQTTClient-C/src",
    "//applications/sample/wifi-iot/app/paho_mqtt/MQTTClient-C/src/ohos",
  ]
}
```

> **知识点**：  
> - `static_library("xxx")` 定义一个静态库目标，名称 `mqtt_sensor_419` 会对应生成 `libmqtt_sensor_419.a`。  
> - `include_dirs` 告诉编译器去哪里找头文件（`#include "xxx.h"` 的搜索路径）。  
> - `defines` 等价于代码里写 `#define MQTT_TASK`，用于条件编译。

---

### 步骤 5：编写主程序 mqtt_sensor_demo.c

这是本课程的核心文件，按功能块逐段理解：

#### 5.1 头文件引入

```c
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ohos_init.h"   // APP_FEATURE_INIT 宏
#include "cmsis_os2.h"   // osThreadNew / osDelay

#include "MQTTClient.h"  // Paho MQTT 客户端
#include "mqtt_ohos.h"   // OHOS 网络适配

#include "iot_gpio.h"
#include "iot_gpio_ex.h"
#include "iot_errno.h"

#include "aht20.h"
#include "oled_ssd1306.h"
```

#### 5.2 配置宏定义

```c
#define SSID              "你的WiFi名称"
#define PSK               "你的WiFi密码"

#define MQTT_SERVER_IP    "你的Broker地址"
#define MQTT_SERVER_PORT  "1883"
#define MQTT_CLIENT_ID    "ws63_sensor_001"   // 每个客户端需唯一
#define MQTT_TOPIC        "/harmonyos/sensor/data"

#define PUBLISH_INTERVAL_TICK 100  // 100 tick ≈ 1 秒
```

> **重点**：MQTT Topic 的前导 `/` 很重要，`/foo` 和 `foo` 是**两个不同的 Topic**，发布端和订阅端必须完全一致。

#### 5.3 初始化函数

```c
static void InitTempHumiSensor(void)
{
    // 1. 初始化 I²C 总线（GPIO15=SDA，GPIO16=SCL，400KHz）
    IoTGpioInit(1);
    IoSetFunc(IOT_IO_NAME_GPIO_15, IOT_IO_FUNC_GPIO_15_I2C1_SDA);
    IoSetFunc(IOT_IO_NAME_GPIO_16, IOT_IO_FUNC_GPIO_16_I2C1_SCL);
    IoTI2cInit(AHT20_I2C_IDX, AHT20_BAUDRATE);

    // 2. 初始化 OLED（共用同一 I²C，不需要再次初始化总线）
    OledInit();
    OledFillScreen(0x00);                            // 清屏
    OledShowString(0, 0, "Temp:  --.- C", FONT8x16); // 第0行，8x16字体
    OledShowString(0, 2, "Humi:  --.-%", FONT8x16);  // 第2行（y=2表示第2个页面，即第16像素行）
    OledShowString(0, 6, "Connecting...", FONT6x8);   // 第6行，6x8小字体

    // 3. 等待 AHT20 校准完成
    while (IOT_SUCCESS != AHT20_Calibrate()) {
        printf("AHT20 init failed, retrying...\r\n");
        osDelay(20);
    }
}
```

> **知识点**：SSD1306 的 y 坐标以**页（Page）**为单位，每页 8 ��素高。  
> - `y=0`：第 0～7 像素行  
> - `y=2`：第 16～31 像素行（FONT8x16 占两页，所以下一行从 y=4 开始）  
> - `y=6`：第 48～55 像素行（底部状态栏）

#### 5.4 采集并发布函数

```c
static int GetAndPublish(void)
{
    float temperature, humidity;
    char payload[128], line[20];

    // 1. 触发 AHT20 测量
    AHT20_StartMeasure();
    AHT20_GetMeasureResult(&temperature, &humidity);

    // 2. 转换为整数显示（LiteOS printf 不支持 %f，必须手动拆分）
    int t_int = (int)temperature;
    int t_dec = (int)((temperature - t_int) * 100);
    int h_int = (int)humidity;
    int h_dec = (int)((humidity - h_int) * 100);

    // 3. 刷新 OLED
    snprintf(line, sizeof(line), "Temp: %d.%02d C  ", t_int, t_dec);
    OledShowString(0, 0, line, FONT8x16);
    snprintf(line, sizeof(line), "Humi: %d.%02d%%  ", h_int, h_dec);
    OledShowString(0, 2, line, FONT8x16);

    // 4. 构造 JSON 并发布到 MQTT
    snprintf(payload, sizeof(payload),
             "{\"temperature\":%.2f,\"humidity\":%.2f}",
             temperature, humidity);

    MQTTMessage message = {0};
    message.qos = QOS0;
    message.payload = payload;
    message.payloadlen = strlen(payload);
    MQTTPublish(&client, MQTT_TOPIC, &message);
}
```

> **常见坑 1**：LiteOS-M 的安全 `printf` 不支持 `%f`，会报 `vsnprintf_s failed`。  
> 解决方案：用 `(int)` 拆分整数和小数部分，改用 `%d.%02d` 格式。  
>
> **常见坑 2**：`snprintf` 中 `%%` 才能输出一个 `%` 号。

#### 5.5 MQTT 连接流程

```c
// 步骤一：网络初始化
NetworkInit(&network);
MQTTClientInit(&client, &network, 5000,
               sendbuf, sizeof(sendbuf),
               readbuf, sizeof(readbuf));

// 步骤二：TCP 连接到 Broker
NetworkConnect(&network, MQTT_SERVER_IP, port);

// 步骤三：MQTT 握手
MQTTPacket_connectData connectData = MQTTPacket_connectData_initializer;
connectData.MQTTVersion = 4;        // 使用 MQTT 3.1.1
connectData.clientID.cstring = (char *)MQTT_CLIENT_ID;
// 匿名 Broker 不需要设置 username/password
MQTTConnect(&client, &connectData);

// 步骤四：循环发布
while (1) {
    GetAndPublish();
    osDelay(PUBLISH_INTERVAL_TICK);
}
```

> **知识点**：MQTT 版本号对应关系：  
> - `MQTTVersion = 3` → MQTT 3.1  
> - `MQTTVersion = 4` → MQTT 3.1.1（最常用）

#### 5.6 任务入口（系统启动钩子）

```c
static void mqttSensorEntry(void)
{
    osThreadAttr_t attr = {0};
    attr.name       = "mqttSensorTask";
    attr.stack_size = 0x2000;   // 8KB 栈空间
    attr.priority   = osPriorityNormal;
    osThreadNew(mqttSensorTask, NULL, &attr);
}

APP_FEATURE_INIT(mqttSensorEntry);  // 注册为阶段8（应用层功能）启动
```

> **知识点**：`APP_FEATURE_INIT` 是 `ohos_init.h` 提供的宏，等价于把函数注册为系统启动第 8 阶段的回调，系统启动时自动调用。栈大小 `0x2000`（8KB）比默认值大，因为 MQTT + WiFi 需要较多栈空间。

---

### 步骤 6：注册组件到系统

OpenHarmony 的 SDK 构建系统需要在两处额外注册新组件，否则链接器找不到目标库。

#### 6.1 修改 app/BUILD.gn

文件路径：`applications/sample/wifi-iot/app/BUILD.gn`

```gn
lite_component("app") {
  features = [
    "419_mqtt_sensor:mqtt_sensor_419",          # 主模块
    "paho_mqtt/MQTTPacket/src:paho-embed-mqtt3c",    # MQTT Packet 库
    "paho_mqtt/MQTTClient-C/src:paho-embed-mqtt3cc", # MQTT Client 库
    "14_easy_wifi/src:easy_wifi",               # WiFi 连接库
  ]
}
```

> **知识点**：格式为 `"目录:target名"`，目录相对于当前 BUILD.gn 所在目录。只有在 features 里列出的模块才会被编译。

#### 6.2 修改 config.py（注册到 SDK 构建）

文件路径：`device/soc/hisilicon/ws63v100/sdk/build/config/target_config/ws63/config.py`

在 `'ws63-liteos-app'` 的 `'ram_component'` 列表末尾添加：

```python
"mqtt_sensor_419", "paho-embed-mqtt3c", "paho-embed-mqtt3cc", "easy_wifi"
```

同时注释掉原来的 `"helloworld"`：

```python
# "helloworld"   ← 注释掉
```

#### 6.3 修改 ohos.cmake（注册到链接器）

文件路径：`device/soc/hisilicon/ws63v100/sdk/libs_url/ws63/cmake/ohos.cmake`

在 `ws63-liteos-app` 的 `set(COMPONENT_LIST ...)` 中，替换 `"helloworld"` 为：

```cmake
"mqtt_sensor_419" "paho-embed-mqtt3c" "paho-embed-mqtt3cc" "easy_wifi"
```

> **知识点**：为什么要改三处？  
> - `app/BUILD.gn`：GN 构建系统负责**编译**各模块生成 `.a` 静态库  
> - `config.py`：SDK 的 Python 构建脚本控制哪些库参与**SDK 级别构建**  
> - `ohos.cmake`：CMake 链接脚本控制最终 **ELF 链接**时包含哪些静态库  
> 三者缺一不可，否则会出现 `cannot find libxxx.a` 链接错误。

---

## 五、编译与烧录

### 编译

```bash
# 进入源码根目录
cd /home/hispark/ws63_ohos

# 设置目标板并全量编译
hb set -p nearlink_dk_3863 && hb build -f
```

编译成功后固件位于：
```
out/nearlink_dk_3863/nearlink_dk_3863/ws63-liteos-app/ws63-liteos-app_all.fwpkg
```

### 烧录（BurnTool）

1. IPOP 断开串口连接
2. BurnTool：Select file → 选择 `.fwpkg` → Connect → 开发板 Reset → 等待 `Execution Successful` → Disconnect
3. IPOP 重新连接串口
4. 开发板 Reset，观察日志

---

## 六、预期效果

### 串口日志

```
AHT20 ready.
Connect success.
MQTT connected to ip:1883, topic=/harmonyos/sensor/data
temp: 34.12 C, humi: 35.35 %
MQTT Publish OK: {"temperature":34.12,"humidity":35.35}
temp: 34.13 C, humi: 35.31 %
MQTT Publish OK: {"temperature":34.13,"humidity":35.31}
```

### OLED 屏幕

```
┌────────────────────────────┐
│ Temp: 34.12 C              │  ← 第0行（FONT8x16，16像素高）
│                            │
│ Humi: 35.35%               │  ← 第2行（FONT8x16）
│                            │
│                            │
│                            │
│ MQTT: ip        │  ← 第6行（FONT6x8，小字）
└────────────────────────────┘
```

### MQTT 订阅验证

使用 MQTT 客户端订阅 `/harmonyos/sensor/data`，每秒收到：

```json
{"temperature":34.12,"humidity":35.35}
```

---

## 七、常见问题排查

| 现象 | 原因 | 解决方法 |
|---|---|---|
| `Output illegal string! vsnprintf_s failed!` | `printf` 使用了 `%f` | 改用整数格式 `%d.%02d` |
| `libeasy_wifi.a not found` | `app/BUILD.gn` 漏掉 easy_wifi | 添加 `"14_easy_wifi/src:easy_wifi"` |
| MQTT 收不到消息 | Topic 前导 `/` 不一致 | 发布端和订阅端 Topic 必须完全相同 |
| `AHT20 init failed` 一直循环 | I²C 接线错误或未接 | 检查 GPIO15/16 接线 |
| OLED 无显示 | I²C 地址冲突或接线错误 | 确认 OLED VCC 是 3.3V，不是 5V |
| WiFi 连接失败 | SSID/PSK 错误 | 检查宏定义，注意大小写和空格 |

---

## 八、扩展练习

1. **修改上报频率**：将 `PUBLISH_INTERVAL_TICK` 从 100 改为 500，观察变化
2. **添加报警功能**：当温度超过 35°C 时，在 OLED 第 4 行显示 `WARNING: HOT!`
3. **断线重连**：当 `MQTTPublish` 返回失败时，尝试重新连接 MQTT Broker
4. **订阅控制**：订阅另一个 Topic，接收来自云端的控制指令

---

*本课程代码位于 `applications/sample/wifi-iot/app/419_mqtt_sensor/`*
