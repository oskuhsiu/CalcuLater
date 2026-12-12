# Calcu Later

> 給 **5～8 歲兒童**的 iOS 數學練習 app，對齊台灣 108 課綱 G1～G3。

由「梅西老師」(math 諧音) 陪著小朋友練計算：學一學（教學）、練一練（刷題）、想一想（應用題），三個主入口。視覺走兒童友善路線（糖果色、SF Rounded、大圓角、軟陰影、spring 動畫），預設用 4 選 1 選擇題快速回饋，答錯 2 次自動彈出視覺化教學。

---

## 三大主入口

| 入口 | 內容 | 適合 |
|---|---|---|
| 📘 **學一學**（Lessons） | L1～L5 加減課、二年級直式乘法、九九乘法表與分段練習 | 從加減、九九乘法開始，練習進退位和部分積 |
| ✏️ **練一練**（Drills） | 20 以內、100 以內或三位數的運算，搭配逐步進退位與分組教學 | 7～8 歲熟練計算 |
| 🤔 **想一想**（Word Problems） | 195 個應用題模板，對齊 108 課綱 G1～G3，含未知數逆推、二步驟、有餘除法、分數識別、單位換算 | 全年齡（按年級選） |

### 二年級乘法

在「學一學」點「二年級乘法」，可選九九乘法表、兩位數 × 一位數或兩位數 × 兩位數。兩門直式課先看可朗讀的示範，再做 10 題練習。

在直式示範或「看怎麼算」開啟的解說中，按「一步一步看」可用左右箭頭逐步查看。按「看完整做法」即可回到整題解說。

### 練習長度與手寫引導

「練一練」和「想一想」預設使用無限練習，按「下一題」持續出題，按「休息」查看這次收穫。摘要只計入已作答或已對照的題目；當前尚未完成的題目不計入。設定的「練習長度」可改為每輪 10 題。「學一學」與錯題重練使用各自固定的題數。

在設定選擇「手寫草稿」後，頂部依序為「休息／看怎麼算」、小字題號與題目及工具、全寬提示；其餘空間全部供作答。手機上的引導設定、清除、復原及看答案／下一題使用圖示，答案與下一題共用同一位置。長題目與提示可各自捲動。

- 「設定 → 手寫草稿 → 手寫方式」可選引導書寫或自由書寫。自由書寫保留題目、運算符號、線條與定位點，隱藏格框及提示。練習時也能從「引導設定」切換，保留筆跡。
- 「乘法寫法」可選標準直式或分解乘法。分解乘法把兩數各位依次相乘，按位值分列後加總。引導書寫的部分積可選「左移留白」或「右側補零」。
- 標準直式的進位位置預設為「sol model 法」，在每排結果上方記進位。也可選擇「被乘數上方」、「答案下方」或「心算進位」。切換分解乘法會保留原本的進位偏好。
- 點「引導設定」（手機為滑桿圖示）可獨立勾選「數量與列式、運算符號、計算步驟、進位記號、借位記號、檢查」，也可全部開啟或關閉。偏好即時套用各張計算紙並儲存，下次進入仍會沿用。
- 只顯示本題適用且已開啟的引導步驟。在目前亮框內下筆，或從框外劃過亮框，都會從第一次碰到框時開始計時。1 秒後進入下一步，提早抬筆或繼續書寫都可以。同一筆最多推進一步。
- 每張紙的每個框只自動觸發一次，後續補筆、復原、清除或切換設定不會重新觸發；上一步／下一步可手動返回或略過。
- 切換項目不重排格位、不清筆跡或復原紀錄；全部關閉後再開啟，會從保留的位置續接。檢查步驟只供自己回看，答案仍需按「對照答案」才顯示。
- 加法將進位記號引導到下一欄上方；減法逐段引導借出、借入的位置，跨零借位保留兩層改寫區。
- 乘法提供各列部分積、位數起點、進位與最後相加；長除法提供商、乘回、相減、帶下與餘數的位置，支援多位數乘數、除數及商中的零。
- 計算紙依作答區寬高等比例縮放，數字、格線與筆跡一起變動。長直式保留可書寫的格子大小，書寫區停用手勢平移與縮放。長題目可點頂部頁碼切換頁面。引導跨頁時會在抬筆後切到目標頁，右側定位按鈕可回到目前書寫格。
- 應用題先使用中性的數量關係框；缺項保留問號位置，二步驟提供兩行，分數提供上下書寫框。
- 應用題的「計算紙 → 新增計算紙」可自行選加減乘除，再輸入想試算的兩個數。輸入使用非負整數，減法前數不少於後數，除數大於零；不從故事預選算法或填入中間結果。
- 可在題目草稿與多張計算紙之間切換；每張保留自己的筆跡、復原紀錄、引導步驟與紙張位置，下一題才重設整組計算紙。
- 「復原」可撤回筆畫或恢復剛清除的草稿。
- 「看答案」（手機為眼睛圖示）顯示答案並保留草稿，接著同一位置切換為下一題。手寫內容不辨識、不判分，引導書寫不會自動填入答案、運算符號或中間結果。

---

## 應用題：對齊 108 課綱 G1～G3

`WordProblemCatalog.plist` 收錄 **195 個模板**，按年級對應下列課綱項目。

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

同一輪 10 題內不會重複模板，無限練習也會避開最近 9 題的模板。分數選項的數值各不相同。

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
- 支援 iOS 18.2 以上。畫面由 UIKit 程式建構，啟動畫面使用 `LaunchScreen.storyboard`。
- 鎖定淺色模式（`UIUserInterfaceStyle = Light`，兒童 app 不需深色）

### 主要模組
```
Calcu Later/
├── 資料模型
│   ├── ArithmeticProblem        標準算式
│   ├── ArithmeticTeachingSequence  加減直式與位值交換步驟
│   ├── WordProblem              應用題（含 missingAddend/Subtrahend/Minuend、二步驟、分數）
│   ├── WordProblemTemplate      題型模板與載入
│   ├── WordProblemCatalog.plist 應用題內容與出題條件
│   └── WordProblemGenerator     隨機抽題 + 約束驗證
│
├── 教學畫面
│   ├── MathConceptView          點點圖、等分和分數
│   ├── VerticalArithmeticBoardView  加減直式進退位
│   └── LessonIntroView           合十法 / 破十法十格教學
│
├── 答題介面
│   ├── MultipleChoiceAnswerView 4 選 1（整數 + 字串雙模式）
│   ├── DistractorGenerator      錯誤選項生成（含 fraction 分支、auxiliary 強制干擾）
│   └── DrawingCanvasView        手寫板
│
├── 三大入口 ViewController
│   ├── MainMenuViewController
│   ├── LessonsHomeViewController + LessonProgressStore
│   ├── WordProblemHomeViewController
│   └── PracticeViewController（課程練習、計算練習、應用題）
│
├── 系統
│   ├── SettingsManager / SettingsViewController
│   ├── SoundManager（SystemSoundID + UINotificationFeedbackGenerator）
│   ├── MascotView（梅西老師）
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
| `SmokeTests` | 5 | 首頁、課程、乘法表及練習畫面初始化 |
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

**梅西老師**（math 諧音）是首頁與練習畫面的陪讀角色。待機時微浮動，選對答案會放大，答錯時會輕輕傾斜。

無外部美術授權限制，可自由改編。

---

## 文件

- **`PLAN.md`** — 開發計畫與視覺規範。
- **`PLAN.md` §1** — 視覺語言（Design System）：配色、字體、間距、動畫原則、無障礙準則。所有新 UI 都該先回頭看這節。
- **`CalcuLaterAndroid/`** — Android 對照版（部分直式 UI 是 iOS 的參考來源）。
