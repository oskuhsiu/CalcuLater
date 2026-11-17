# Calcu Later

> 給 **5～8 歲兒童**的 iOS 數學練習 app，對齊台灣 108 課綱 G1～G3。

由「梅西老師」(math 諧音) 陪著小朋友練計算：學一學（教學）、練一練（刷題）、想一想（應用題），三個主入口。視覺走兒童友善路線（糖果色、SF Rounded、大圓角、軟陰影、spring 動畫），預設用 4 選 1 選擇題快速回饋，答錯 2 次自動彈出視覺化教學。

---

## 三大主入口

| 入口 | 內容 | 適合 |
|---|---|---|
| 📘 **學一學**（Lessons） | L1～L5 加減課（5 以內 / 10 以內 / 不退位減 / 合十法 / 破十法）+ 九九乘法表（分段解鎖 + TTS 朗讀） | 5～6 歲剛接觸數學 |
| ✏️ **練一練**（Drills） | 20 以內 / 100 以內 / 三位數加減 + 直式進退位視覺化（含 spring 逐位揭露動畫） | 7～8 歲熟練計算 |
| 🤔 **想一想**（Word Problems） | 195 個應用題模板，對齊 108 課綱 G1～G3，含未知數逆推、二步驟、有餘除法、分數識別、單位換算 | 全年齡（按年級選） |

### 練習長度與手寫引導

「練一練」和「想一想」預設使用無限練習，按「下一題」持續出題，按「休息」查看這次收穫。摘要只計入已作答或已對照的題目；當前尚未完成的題目不計入。設定的「練習長度」可改為每輪 10 題。「學一學」與錯題重練使用各自固定的題數。

在設定選擇「手寫草稿」後，頂部依序為「休息／看怎麼算」、小字題號與題目及工具、全寬提示；其餘空間全部供作答。手機上的引導設定、清除、復原及看答案／下一題使用圖示，答案與下一題共用同一位置。長題目與提示可各自捲動。

- 點「引導設定」（手機為滑桿圖示）可獨立勾選「數量與列式、運算符號、計算步驟、進位記號、借位記號、檢查」，也可全部開啟或關閉。偏好即時套用各張計算紙並儲存，下次進入仍會沿用。
- 只顯示本題適用且已開啟的引導步驟。Touch Down 必須在目前亮框內，同一筆 Touch Up 後才推進，抬起位置不限；框外起筆後移入不會觸發，也不辨識寫了什麼。
- 每張紙的每個框只自動觸發一次，後續補筆、復原、清除或切換設定不會重新觸發；上一步／下一步可手動返回或略過。
- 切換項目不重排格位、不清筆跡或復原紀錄；全部關閉後再開啟，會從保留的位置續接。檢查步驟只供自己回看，答案仍需按「對照答案」才顯示。
- 加法將進位記號引導到下一欄上方；減法逐段引導借出、借入的位置，跨零借位保留兩層改寫區。
- 乘法提供各列部分積、位數起點、進位與最後相加；長除法提供商、乘回、相減、帶下與餘數的位置，支援多位數乘數、除數及商中的零。
- 計算紙依作答區寬高等比例縮放，數字、格線與筆跡一起變動。長直式保留可書寫的格子大小，超出部分可用兩指移動畫紙。自動推進時，能同時保留前後兩格才自動定位，否則保持紙張位置；右側定位按鈕可顯示目前書寫格。
- 應用題先使用中性的數量關係框；缺項保留問號位置，二步驟提供兩行，分數提供上下書寫框。
- 應用題的「計算紙 → 新增計算紙」可自行選加減乘除，再輸入想試算的兩個數。輸入使用非負整數，減法前數不少於後數，除數大於零；不從故事預選算法或填入中間結果。
- 可在題目草稿與多張計算紙之間切換；每張保留自己的筆跡、復原紀錄、引導步驟與紙張位置，下一題才重設整組計算紙。
- 「復原」可撤回筆畫或恢復剛清除的草稿。
- 「看答案」（手機為眼睛圖示）顯示答案並保留草稿，接著同一位置切換為下一題。手寫內容不辨識、不判分，引導不會自動填入答案、運算符號或中間結果。

---

## 應用題：對齊 108 課綱 G1～G3

`WordProblemTemplate.m` 共 **195 個模板**，覆蓋以下課綱項目：

### 一年級（G1，63 模板）
- 100 以內加減（不進退位 + 進退位）
- 比較差量題型（「哥哥比弟弟多幾個」）
- **未知數三變體**：
  - 未知數在前（`□ + 5 = 13`）— 加法逆推
  - 未知數在中（`13 − □ = 5`）— 減法找減數
  - 被減數未知（`□ − 5 = 8`）— 減法找被減數

### 二年級（G2，64 模板）
- 1000 以內加減（含進退位）
- 九九乘法
- 量與測量：長度（公分/公尺）、時間（時/分）、重量（公斤/公克）
- 二步驟解題（`a ± b ± c`）

### 三年級（G3，68 模板）
- 10000 以內加減
- 二、三位數 × 一位數乘法
- 除法（整除 + 有餘數）
- 分數初步（真分數識別）
- 單位換算（時/分/秒、公里/公尺/公分、公斤/公克、公升/毫升）

生活情境包含分類與等量補足、反向比較、數線距離、雙向名次、閱讀末頁、變動後比較、路線差、時刻與時長、預算與盤點差、逆求單價、長度倍數、完整材料段數，以及集合與時間進度分數。

### 題型特殊渲染
| 題型 | 等式面板顯示 | 內部計算 |
|---|---|---|
| 標準 | `28 + 47 = ?` | `a OP b = ans` |
| 未知數在前 | `? + 5 = 13` | `13 − 5 = 8` |
| 未知數在中 | `13 − ? = 5` | `13 − 5 = 8` |
| 被減數未知 | `? − 5 = 8` | `5 + 8 = 13` |
| 二步驟 | `100 − 30 − 20 = ?` | 中間結果驗證 > 0 |
| 有餘除法 | `23 ÷ 4 = 5⋯3 顆` | 只問商 |
| 分數識別 | `答案：1/4` | MCQ 走字串模式 |

---

## 工程概覽

### 平台與框架
- iOS（Objective-C + UIKit；Xcode 16 file-system synchronized groups）
- 程式建構 layout（無 Storyboard）；最小支援版本見 `Info.plist`
- 鎖定淺色模式（`UIUserInterfaceStyle = Light`，兒童 app 不需深色）

### 主要模組
```
Calcu Later/
├── 資料模型
│   ├── ArithmeticProblem        標準算式
│   ├── ArithmeticSolution       直式步驟（含 carry/borrow）
│   ├── WordProblem              應用題（含 missingAddend/Subtrahend/Minuend、二步驟、分數）
│   ├── WordProblemTemplate      題型模板 + Catalog
│   └── WordProblemGenerator     隨機抽題 + 約束驗證
│
├── 視覺化提示（HintView）
│   ├── AdditionHintView         加法直式（彩色進位帽）
│   ├── SubtractionHintView      減法直式（三層借位 + 6 色循環）
│   ├── AnimatedHintView         spring 逐位揭露 + 音效
│   └── MakeBreakTenHintView     合十法 / 破十法
│
├── 答題介面
│   ├── MultipleChoiceAnswerView 4 選 1（整數 + 字串雙模式）
│   ├── DistractorGenerator      錯誤選項生成（含 fraction 分支、auxiliary 強制干擾）
│   └── DrawingCanvasView        手寫板
│
├── 三大入口 ViewController
│   ├── MainMenuViewController
│   ├── LessonsHomeViewController + LessonViewController + LessonProgressStore
│   ├── ViewController（刷題）
│   └── WordProblemHomeViewController + WordProblemViewController
│
├── 系統
│   ├── SettingsManager / SettingsViewController
│   ├── SoundManager（SystemSoundID + UINotificationFeedbackGenerator）
│   ├── MascotView（梅西老師，6 種情緒）
│   └── ChildUIKit（共用視覺常數）
```

### 設計取捨

1. **內部 op 與顯示 op 分離**：missing minuend 內部 `op="+"` 但等式顯示為減法 — 教孩子加減互逆。
2. **二步驟只支援 + / −**（同優先級）：避開「先乘除後加減」對 G2 的認知過早。
3. **二步驟 MCQ 必含 intermediate**：透過 `ArithmeticProblem.auxiliaryDistractor` 鎖定「忘了第二步」的典型錯誤。
4. **有餘除法只問商**：餘數在等式面板顯示但不出選項，避免 distractor 邏輯混亂。
5. **分數只做識別**：MCQ 改走 `configureWithChoiceTitles:correctIndex:` 字串模式（同分母加減未做，需擴展 model）。
6. **MCQ 字串模式與整數模式並存**：`explicitCorrectIndex == NSNotFound` 時走舊整數比對；否則用 index 比對。

---

## 開發

### Build

```bash
xcodebuild -project "Calcu Later.xcodeproj" -scheme "Calcu Later" \
  -sdk iphonesimulator -configuration Debug \
  -destination 'generic/platform=iOS Simulator' build
```

### Tests

```bash
xcodebuild test -project "Calcu Later.xcodeproj" -scheme "Calcu Later" \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

主要測試套件：

| Suite | 數量 | 涵蓋 |
|---|---|---|
| `WordProblemGeneratorTests` | 12 | 各年級數值範圍、missing addend/subtrahend/minuend invariants、二步驟、有餘除法、分數真分數、MCQ 選項涵蓋率 |
| `SmokeTests` | 8 | VC 初始化、make/break ten hint configure |
| `DistractorGeneratorTests` | 6 | 干擾項唯一性、不含正解、非負 |
| `ProblemGeneratorTests` | ~10 | drill tier、運算子篩選 |
| `Calcu_LaterUITestsLaunchTests` | 4 | UI 啟動 smoke |

新增檔案會自動納入 target（Xcode 16 file-system synchronized groups），不必改 `project.pbxproj`。

---

## 設定與配置

`SettingsViewController` 從 `MainMenuViewController` 右上角進入。可調：

- **答題模式**：MCQ（預設）/ 手寫
- **練習長度**：無限練習（預設）/ 每輪 10 題
- **刷題 Tier**：D1 (20 內) / D2 (100 內) / D3 (三位數+) / D4 (混合)
- **運算類型**：加、減（乘除 v2）
- **音效開關**、**梅西老師（吉祥物）開關**
- **手寫引導**：在練習頁開關；「看怎麼算」可查看完整做法

題目範圍、運算與答題方式在下次進入練習時套用；手寫頁的引導選單會立即套用並儲存。

---

## 角色與品牌

**梅西老師**（math 諧音）— 自製 chibi 風格小老師（戴眼鏡、拿教鞭、抱書本），6 種情緒 frame（portrait / desk 各 3 frame），對應 `MascotView.h` 的 `MascotEmotion` enum：

- `idle`（微浮動）
- `happy`（答對放大）
- `cheering`（5 連對大跳）
- `shake`（答錯柔搖頭）
- `thinking`（傾斜）
- `talking`（說話擺動）

無外部美術授權限制，可自由改編。

---

## 文件

- **`PLAN.md`** — 完整開發計畫，按 Phase 1～12 記錄已完成 / 延後 / v2 項目。每動工一階段就 update。
- **`PLAN.md` §1** — 視覺語言（Design System）：配色、字體、間距、動畫原則、無障礙準則。所有新 UI 都該先回頭看這節。
- **`CalcuLaterAndroid/`** — Android 對照版（部分直式 UI 是 iOS 的參考來源）。

---

## 已知缺口（v1 收尾 / v2 範圍）

- ❌ Dynamic Type / 高對比 / iPad 大畫面排版未實機驗證
- ❌ `SubtractionHintView` 手機橫向窄場景未驗證
- ❌ XCUITest 端到端流程缺
- ⏸ 直式乘法、長除法（v2，Android 也尚未實作）
- ⏸ 同分母分數加減（v2，model 需擴展）
- ⏸ 九九乘法自製錄音音檔（目前用 TTS 暫代）
- ⏸ 雲端 TTS 預烤梅西語音（PLAN §12 已調研，待決定）

詳細缺口清單見 `PLAN.md` §10 與 §13.4 / §16.5。
