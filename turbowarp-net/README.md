# TurboWarp 网络管理插件

给 TurboWarp Desktop 加的 Windows 网络控制/检测能力：**开关网络、检测状态、识别以太网/WiFi、连接质量、IPv4 地址**等。

## 架构

和已有的 BLE 插件一样，分两层：

```
TurboWarp 扩展 (extension.js, 非沙盒)
        │  HTTP fetch
        ▼
本地桥  bridge/server.js   127.0.0.1:8767
        │  启动隐藏的 PowerShell
        ▼
Windows PowerShell 5.1 + network.ps1
   Get-NetAdapter / Get-NetConnectionProfile / netsh wlan / Get-NetIPAddress
```

## 文件

| 文件 | 作用 |
|---|---|
| `extension.js` | TurboWarp 扩展主体，27 个积木 |
| `bridge/server.js` | 本地 HTTP 桥，监听 8767 |
| `bridge/network.ps1` | Windows 网络检测/控制脚本 |
| `bridge/guard.ps1` | 看门狗：桥挂了就拉起 |
| `bridge/launcher.vbs` | 看门狗的无窗口启动器 |

## 安装

1. TurboWarp → 积木区左下角 **＋** → **自定义扩展** → **文件** → 选 `extension.js`
2. **必须勾选「在不沙盒环境下运行」**
3. 加载后出现绿色 **「网络管理」** 分类

桥服务已注册为 `TurboWarpNetBridgeGuard` 计划任务（每 2 分钟检查一次），开机自动保持运行；也可手动运行：

```
node bridge/server.js 8767
```

## 积木一览

### 总览 / 互联网
- `网络桥已连接?` / `刷新网络状态`（用检测类积木前先刷新一次）
- `已连接互联网?`（网关 ICMP + DNS 解析 + TCP:80 三重检测）
- `默认网关` / `DNS 可用?`

### WiFi
- `存在无线网卡?` / `WiFi 开关已开?` / `WiFi 已连接?`
- `打开 WiFi 开关` / `关闭 WiFi 开关`（WinRT 无线电，失败回退 netsh）
- `启用无线网卡` / `禁用无线网卡`
- `当前 WiFi 名称(SSID)` / `WiFi 信号强度 (%)` / `WiFi 质量`（excellent/good/fair/poor/none）
- `WiFi IPv4 地址`

### 以太网
- `存在以太网?` / `以太网已连接?`
- `启用以太网` / `禁用以太网`
- `以太网质量` / `以太网链路速度 (Mbps)` / `以太网 IPv4 地址`

### IPv4 / 排错
- `所有 IPv4 地址`（多行文本）
- `第 [N] 个 IPv4 地址` / `IPv4 地址数量`
- `网络插件最后错误`

## 注意

- 检测类积木读取的是**最近一次刷新**的缓存；做操作后会自动刷新。开机后先放一个 `刷新网络状态`。
- `打开/关闭 WiFi 开关` 和 `启用/禁用无线网卡` 是不同层次：前者是无线电软开关，后者是网卡设备本身。
- `WiFi 质量` 依据信号百分比：≥80 excellent，≥60 good，≥40 fair，>0 poor，否则 none。
- `以太网质量` 依据链路速度和错误计数：≥900Mbps 且零错误 excellent，≥90Mbps 且零错误 good，≥10Mbps fair，否则 poor/down。