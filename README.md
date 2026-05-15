# AutoClicker

macOS 用のシンプルなネイティブ連続クリックアプリ。SwiftUI 製。

## 機能

- 現在のマウス位置をワンクリックでキャプチャ（即時 / 3秒後 / 5秒後）
- クリック間隔（ミリ秒）と最大クリック回数を指定（0 で無限）
- シングルクリック / ダブルクリック の切り替え
- グローバルホットキー
  - **F6** : 開始 / 停止のトグル（他アプリにフォーカスがあっても動作）
  - **ESC** : 停止
- GUI の「開始 / 停止」ボタン

## 必要環境

- macOS 13 (Ventura) 以降
- Xcode Command Line Tools
  ```bash
  xcode-select --install
  ```

## ビルド方法

```bash
cd AutoClicker
chmod +x build.sh
./build.sh
```

完了すると `build/AutoClicker.app` が生成されます。

ユニバーサルバイナリ（Intel + Apple Silicon）が欲しい場合：

```bash
UNIVERSAL=1 ./build.sh
```

## 起動方法

```bash
open build/AutoClicker.app
```

または Finder で `build/AutoClicker.app` をダブルクリック。

> **初回起動時の Gatekeeper**
> 「開発元を確認できないため開けません」と出る場合は、Finder で右クリック → 「開く」を選び、警告ダイアログで「開く」を押してください。一度許可すれば次回からはダブルクリックで起動できます。

## 権限の許可（重要）

連続クリックを行うには macOS の権限が必要です。初回起動後、`システム設定` →
`プライバシーとセキュリティ` で以下を有効にしてください。

1. **アクセシビリティ** — クリックを送信するため
2. **入力監視**（要求された場合） — マウス位置とキー入力を読むため

許可後、AutoClicker を一度終了して再起動してください。

## 使い方

1. アプリを起動
2. クリックしたい場所にマウスカーソルを置く
3. **「3秒後に取得」**（または「いますぐ取得」）をクリック
4. 表示された X, Y 座標が目的の位置になっていることを確認
5. 間隔（ms）と回数を設定
6. **開始** ボタン or **F6** で開始
7. 停止は **停止ボタン / F6 / ESC** のいずれか

## ファイル構成

```
AutoClicker/
├── AutoClicker.swift    # アプリ本体 (SwiftUI + Carbon HotKey + CGEvent)
├── Info.plist           # .app バンドルのメタデータ
├── build.sh             # ビルドスクリプト
└── README.md            # このファイル
```

## カスタマイズ

ホットキーを変える: `AutoClicker.swift` 末尾の `HotKeyManager.shared.register` 呼び出し内、
`kVK_F6` / `kVK_Escape` を別の `kVK_*` 定数に変更してください（`Carbon.HIToolbox` にあります）。

修飾キー付き（例: ⌘⌥F6）にしたい場合は `modifiers:` 引数に
`UInt32(cmdKey | optionKey)` などを渡します。

## 注意

- 自分のクリック操作で位置を再キャプチャすると、AutoClicker のウィンドウ上を
  クリックする座標が記録されてしまうので、**「3秒後に取得」を使ってマウスを目的の場所に動かす** のがおすすめです。
- マルチディスプレイ環境ではメインディスプレイを基準に座標変換しています。
  外部ディスプレイ上をクリックしたい場合は、メインディスプレイの設定を確認してください。
