# 屏幕时间编辑器（iOS）

改 iPhone「设置 → 屏幕使用时间」里显示的用时数据。
用于 **非越狱设备 + 全能签签名安装**。

## 它做什么

读 `/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent/Store/RMAdminStore-Local.sqlite`，
这个就是屏幕使用时间的本地数据库。

- 概览页：看数据库在不在、表结构、行数，导出诊断文件
- 改用量页：自动识别用量表，把「今天」的用量改成指定分钟数
- SQL 页：直接写 SQL 改（给高级用法）
- 备份页：一键备份 / 还原

改之前会自动备份到 App 的 Documents/STBackups 目录，改坏了能还原。

## 编译出 IPA

### 方法一：GitHub Actions（不用 Mac）

1. 建一个 GitHub 仓库，把这个文件夹整个推上去
2. 仓库里 Actions 会自动跑，跑完在页面的 Artifacts 里下载 `ScreenTimeEditor-unsigned-ipa`
3. 解压得到 `ScreenTimeEditor.ipa`

### 方法二：Mac + Xcode

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project ScreenTimeEditor.xcodeproj -scheme ScreenTimeEditor \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/ScreenTimeEditor.app Payload/
zip -ry ScreenTimeEditor.ipa Payload
```

## 全能签签名（关键）

签名的「权限 / Entitlements / 自定义 entitlements」里，要加上
`ScreenTimeEditor.entitlements` 里这几个键（把文件内容贴进去即可）：

```xml
<key>platform-application</key><true/>
<key>com.apple.private.security.no-sandbox</key><true/>
<key>com.apple.private.skip-library-validation</key><true/>
<key>get-task-allow</key><true/>
```

没有这几条权限，App 打不开 `/var/mobile/Library/...`，概览页会显示「读不到数据库」。

免费个人证书签不出这些权限（Apple 的 provisioning profile 不放这些坑），
一般要用企业证书。签完装上去看「概览」页能不能读到数据库就能知道成没成。

## 用法

1. 手机上先打开「设置 → 屏幕使用时间」，让它先建好数据
2. 关掉「在设备之间共享」（否则可能被 iCloud 同步盖回来）
3. 装好 App → 打开 → 点「扫描」，看认出了哪些表
4. 填分钟数 → 「执行修改」
5. 回「设置 → 屏幕使用时间」看结果；没变就重启手机

## 说明

- 数据库结构各 iOS 版本会有差异，自动识别是按列名猜的
  （名字里带 DURATION / SECS / SECONDS / ELAPSED 的当用量列，带 TIMESTAMP / START / DATE / END 的当时间列）。
  猜不中的话，把「概览」页导出的诊断文件发出来，手写 SQL 更准。
- 时间是按 Apple 纪元（2001-01-01）和 Unix 纪元两种都可能去匹配的。
- 屏幕使用时间的密码不影响这个数据库本身。
