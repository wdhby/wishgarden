# 愿园 Wishgarden · 两周测试版

一个只有自己看得见的愿望，世界各地的陌生人不知道它是什么，却会来帮你浇水。

- App：Flutter（iOS + Android）
- 后端：Supabase（匿名登录 + Postgres 数据库函数）
- 设计说明：`docs/技术设计.md`

## 目录

```
lib/                     App 代码（见技术设计第 6 节）
supabase/migrations/     数据库：表、权限、函数、测试指标视图
assets/images/           地块 5 阶段 × 昼夜（已补成手机竖屏 1080×2340）、世界花园昼夜
assets/audio/            背景音乐（白天/夜晚，已做成无缝循环）、开花音乐、5 个音效
web/                     网页版的名称、颜色和图标（玻璃罐）
.github/workflows/       自动编译网页版和 Android 安装包
.devcontainer/           Codespaces 云端开发环境
test/                    危机词识别、昼夜、图片路径的单元测试
```

## 第一次运行：全部在云端完成，不需要新 Mac

本地电脑只用来开浏览器。GitHub 的云端电脑负责编译，产出两样东西：
- **网页版**：一个测试链接，手机打开后“添加到主屏幕”，就像一个 App；
- **Android 安装包（APK）**：可以直接装到安卓手机上。

### 1. 建 Supabase 项目
1. 在 supabase.com 新建项目，区域选 London。
2. 打开**匿名登录**：Authentication → Sign In / Providers（各版本名字略有不同）→ “Allow anonymous sign-ins”。
3. 打开 SQL Editor，按文件名顺序，把 `supabase/migrations/` 里的每个 `.sql` 文件依次全部粘进去运行（目前有五个：`20261204000000_init.sql`、`20261207000000_blessings.sql`、`20261207120000_blessing_details.sql`、`20261208000000_fix_location.sql`、`20261208120000_plant_freely.sql`）。以后再有新的数据库脚本，也是只运行新增的那一个。
4. 点项目首页顶部的 **Connect**，记下 **Project URL** 和 **Publishable key**（`sb_publishable_` 开头，就是以前的 anon key）。**不要用 Secret key。**

### 2. 把代码放到 GitHub
1. 打开 github.com/new，仓库名 `wishgarden`，选 **Public**（免费账号只有公开仓库能用 GitHub Pages 发布网页）。不要勾选添加 README。
2. 在空仓库页面点 “uploading an existing file”，把 `wishgarden_app` 文件夹**里面的全部内容**拖进去，点 Commit。
   - ⚠ Mac 的访达默认隐藏以 `.` 开头的文件夹（`.github`、`.devcontainer`），先在访达里按 **Cmd + Shift + .** 显示它们，再一起拖。少了 `.github`，就不会自动编译。
   - 仓库公开也没关系：代码里没有任何密码，服务器地址放在下一步的 Secrets 里。愿望文字从不离开用户手机。
3. 仓库 **Settings → Secrets and variables → Actions → New repository secret**，添加两个：
   `SUPABASE_URL` = Project URL，`SUPABASE_ANON_KEY` = Publishable key。
4. 仓库 **Settings → Pages → Build and deployment → Source** 选 **GitHub Actions**。

### 3. 编译
1. 打开仓库的 **Actions** 标签 → 左边点 **build** → 右边 **Run workflow**。大约 5–10 分钟。
2. 全部变绿后：
   - **网页版**：`https://你的GitHub用户名.github.io/wishgarden/`
   - **Android 安装包**：点进这次运行，页面底部 Artifacts 里下载 `wishgarden-android-apk`，解压得到 `app-release.apk`，发到安卓手机上安装（需要允许“安装未知来源应用”）。
3. 如果有红叉：点进去，把红色的那一步展开，整段复制发给我。

以后每次修改代码并提交到 main，都会自动重新编译和发布。

### iPhone 测试包（不需要新 Mac）
每次编译还会在 GitHub 的云端 Mac 上做一个**未签名**的 iPhone 安装包：在 Actions 最新一次运行页面底部的 Artifacts 里下载 `wishgarden-ios-ipa`，解压得到 `wishgarden-ios-unsigned.ipa`。
装到自己的 iPhone 上：
1. 在 Mac 上安装 Sideloadly（sideloadly.io，支持 macOS 10.12 以上）。
2. 用数据线连上 iPhone，打开 Sideloadly，填你的 Apple ID，把 ipa 拖进去，点 Start。
3. iPhone 上：设置 → 通用 → VPN 与设备管理 → 信任你的 Apple ID；设置 → 隐私与安全性 → 打开“开发者模式”（会重启）。
免费 Apple ID 装的 App 7 天后失效，用 Sideloadly 重新装一次即可（数据不丢）。要给几百位测试者用，需要付费开发者账号并走 TestFlight。

### 4.（可选）在浏览器里改代码、实时预览：GitHub Codespaces
仓库页面 → 绿色 **Code** 按钮 → **Codespaces** → Create codespace on main。会打开一个网页版 VS Code，Flutter 已装好。
在 Codespaces 设置里添加同样的两个 Secrets 后，在终端运行 `bash tools/dev_web.sh`，会弹出预览页面。

### 将来有 macOS 14 以上的电脑时
iOS 版需要新版 Xcode，而新版 Xcode 要求 macOS 14 以上。届时：
```bash
flutter create . --org com.alkaidglobal --project-name wishgarden --platforms ios,android,web
flutter run --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…
```
也可以用 Codemagic 这类云端 Mac 服务编译 iOS 版。

## 测试期间怎么操作

- **园丁（冷启动补位）**：在 Supabase 的 Table Editor 里，把你自己设备对应的 `profiles.is_gardener` 改成 `true`。
  园丁浇的水会让对方看到“园丁今天也来看过它”，不会冒充陌生人。
- **看指标**：在 SQL Editor 里查
  `select * from metric_wishes_watered_24h;`
  `select * from metric_daily_waterings;`
  `select * from metric_d7_retention;`
- **调生长门槛**：改数据库函数 `stage_for()` 里的 1 / 5 / 12，立即生效，不用发新版本。

## 已经验证过的

- 数据库脚本在本地 Postgres 16（模拟 Supabase 的 auth 与角色）上完整跑通：种下、匹配最缺水的愿望、每天每人只能浇一次、
  生长阶段、园丁标记、实现后给每位浇水者发回音、删除数据级联、直接写表被拒绝、未登录调用被拒绝、新用户在花园没人时不会被卡住。
- 音乐：白天曲为 E 小调，夜晚曲已降半音到 G 大调，开花曲为 G 大调，与 D 五声音阶的音效都兼容；背景响度约 −23 LUFS。

## 还没验证的（请在第一次运行时留意）

- **Dart 代码没有在 Flutter 环境里编译过**（我的工作环境里没有 Flutter SDK）。第一次在 GitHub Actions 里编译时可能会有少量编译错误，把报错发给我即可。
- 求助热线号码（`lib/services/crisis.dart`）上线前必须逐条核实，尤其是中国的号码。
- 第 5 阶段（白天、夜晚）和夜晚第 1、3、4 阶段的图还需要重做。替换 `assets/images/` 里的同名文件即可，规格：1080×2340，背景色与原图一致。

## 测试版没有做的

推送通知、愿望纪念册、世界花园全景、换手机时的愿望文字备份、英文界面。
