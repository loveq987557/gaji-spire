# 《茄芷袋尖塔》(Gaji Spire) 手機遊玩與匯出指南

本專案同時提供**免安裝手機網頁 PWA 版（iPhone / Android 立即開玩）**與 **Godot 4 行動端原生匯出設定（HTML5 Web / Android APK）**，兩者共用同一份 `gaji-spire/data/*.json` 卡牌、遺物、敵人、渡口事件與升級資料。

---

## 方式 A：免安裝手機瀏覽器立即開玩（推薦・支援 iPhone & Android）

不需安裝 Android Studio、Xcode 或任何 App Store，只要手機與電腦連上同一個 Wi-Fi 即可 10 秒內開玩！

### 啟動步驟
1. 在 Windows 檔案總管開啟 `gaji-spire/` 資料夾，直接雙擊 **`start-mobile.bat`**（或在 PowerShell 執行 `.\start-mobile-server.ps1`）。
2. 終端機會自動偵測本機區網 IP（例如 `http://192.168.1.25:8088/mobile-web/`）並顯示 QR Code。
3. 拿起手機（需與電腦連線至**相同 Wi-Fi**）：
   - **iPhone（Safari）**：用相機掃描 QR Code 開啟網頁後，點擊底部「分享」→ **「加入主畫面（Add to Home Screen）」**，即可享有全螢幕無網址列、自動支援瀏海／動態島與中斷自動存檔的原生 App 體驗。
   - **Android（Chrome）**：開啟網址後點選右上角選單 → **「安裝應用程式（Install app）」** 或 **「加到主畫面」**。

### 手機單手操作小技巧
- **瀏覽手牌**：左右滑動手牌列。
- **查看與出牌**：點一下卡牌展開大字預覽與大顆綠色「打出此牌」按鈕；再次點擊已選取卡牌，或直接**往上滑動超過 60px** 即可快速出牌。
- **音效開關**：首次點擊畫面即會自動解鎖 Web Audio 復古合成音效，可隨時於頂部狀態列切換靜音。

### 常見排錯
- **手機連不上區網網址**：請確認 Windows Defender 防火牆已允許 Python / 8088 連接埠於「私人網路」連線，或使用 `.\start-mobile-server.ps1 -Port 8090` 更換埠號。
- **iPhone 沒有聲音**：請確認機身側邊靜音開關未開啟，並點擊畫面任一按鈕解鎖 Safari 音訊。

---

## 方式 B：使用 Godot 4 匯出 HTML5 Web 或 Android APK

`gaji-spire/export_presets.cfg` 已預先建立兩組完整行動端匯出組態：
- **`Web (HTML5 手機網頁版)`**：單執行緒（`thread_support=false`，無需設定 COOP/COEP 標頭即可在手機 Safari / Chrome 執行）、GL Compatibility、直向 PWA。
- **`Android (APK)`**：Portrait 直向、沉浸全螢幕、ARM64 + ARMv7、含震動權限與 Safe Area / 返回鍵保護。

### 本機環境偵測摘要
- **Godot 引擎**：Godot 4.8 Stable（已安裝）
- **Web Export Templates**：`%APPDATA%\Godot\export_templates\4.8.stable\`（已安裝 `web_nothreads_release.zip`）
- **Android SDK / JDK 17**：尚未安裝（若要匯出 APK 請依下方步驟安裝）

### 1. 匯出 Godot HTML5 Web 版（開箱即可執行）
1. 在 Godot 編輯器上方選單點選 **Project（專案） → Export（匯出）**。
2. 選擇 **`Web (HTML5 手機網頁版)`**，點選 **Export Project（匯出專案）**（輸出至 `gaji-spire/build/web/index.html`）。
3. 亦可用命令列一鍵匯出：
   ```powershell
   & "C:\Users\Tingyuan\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe" --headless --path "c:\Users\Tingyuan\Desktop\解謎專案\gaji-spire" --export-release "Web (HTML5 手機網頁版)" "build/web/index.html"
   ```

### 2. 匯出 Android APK 完整步驟
1. **安裝 Export Templates**：
   開啟 Godot → **Editor（編輯器） → Manage Export Templates（管理匯出範本）** → 點選 **Download and Install（下載並安裝）** 補齊 Android 範本（`android_debug.apk` / `android_release.apk`）。
2. **安裝 JDK 17（OpenJDK）**：
   使用 WinGet 或至 Adoptium 下載 Temurin JDK 17（例如 `winget install EclipseAdoptium.Temurin.17.JDK`）。
3. **安裝 Android SDK**：
   安裝 Android Studio（或 Android Command-line Tools），透過 SDK Manager 安裝：
   - Android SDK Platform 34
   - Android SDK Build-Tools 34.x
   - Android SDK Platform-Tools
4. **產生測試簽章金鑰（Debug Keystore）**：
   ```powershell
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12
   ```
5. **在 Godot 設定路徑**：
   開啟 **Editor（編輯器） → Editor Settings（編輯器設定） → Export → Android**：
   - **Java SDK Path**：指向 JDK 17 目錄
   - **Android SDK Path**：指向 `%LOCALAPPDATA%\Android\Sdk`
   - **Debug Keystore**：指向剛產生的 `debug.keystore`
6. **匯出 APK**：
   開啟 **Project（專案） → Export（匯出）** → 選擇 **`Android (APK)`** → 點選 **Export Project（匯出專案）** 產生 `build/android/gaji-spire.apk`，傳到 Android 手機安裝即可遊玩！
