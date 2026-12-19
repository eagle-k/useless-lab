# コラッツプログレスバーの開発

[アプリの概要](../../README.md) / [仕様](spec/README.md)

セットアップ、Cloudflare Workers の設定は[結果整合性電卓](../eventual-calculator/README.md)と共通です。以下のコマンドは、このアプリのディレクトリで実行します。

```sh
npm run dev         # 開発サーバー
npm test            # 単体テストとプロパティテスト
npm run build       # dist/ に出力
npm run test:smoke  # ビルド済み dist/ を Chromium で確認
npm run preview     # ビルド済み dist/ を Vite で配信
npm run workers:dev # ビルドして Workers のローカル環境で起動
npm run workers:deploy
```

リポジトリのルートからは `npm run dev --workspace collatz-progress` のように `--workspace` を付けて実行できます。

| ファイル                                  | 内容                                       |
| ----------------------------------------- | ------------------------------------------ |
| `src/CollatzProgress/PositiveBigInt.purs` | BigInt による正の整数とコラッツの1ステップ |
| `src/CollatzProgress/Run.purs`            | 1回の実行、履歴、残り時間の見積もり        |
| `src/CollatzProgress/Format.purs`         | 進捗・値・時間の表示文字列                 |
| `src/CollatzProgress/UI/State.purs`       | 画面の状態と操作                           |
| `src/CollatzProgress/UI/Chart.purs`       | グラフの座標と目盛り                       |
| `src/CollatzProgress/UI/Chart/View.purs`  | `halogen-svg-elems` によるSVG描画          |
| `src/CollatzProgress/Component.purs`      | Halogen の描画とタイマー                   |

CI は全アプリをテスト・ビルドし、同じリポジトリからの PR ではプレビュー、`main` への push では本番へ自動デプロイします。初回の設定とロールバック手順は[結果整合性電卓の自動デプロイ](../eventual-calculator/README.md#自動デプロイ)を参照してください。コラッツプログレスバーも、本番への初回デプロイ後から PR のプレビューを利用できます。

PR のプレビューは既存の Worker に `wrangler versions upload` でバージョンを追加するため、Worker がまだない間は Preview チェックが失敗します。最初の PR の前に、このディレクトリで `npx wrangler login` の後に `npm run workers:deploy` を一度実行して Worker を作ってください。手元の作業ツリーがそのまま本番に公開されるため、未マージのコードを公開したくない場合は、先に PR をマージして `deploy` ジョブに Worker を作らせます(その PR の Preview チェックだけは失敗します)。

グラフは `UI.Chart` で座標と目盛りを計算し、状態を持たない `UI.Chart.View` で描画します。SVGの要素・属性には `Halogen.Svg.Elements` と `Halogen.Svg.Attributes` を使い、専用APIのないアクセシビリティ属性は `HP.attr` で指定しています。
