# 結果整合性電卓の開発

[アプリの概要](../../README.md) / [仕様](spec/README.md)

## セットアップ

Node.js はルートの [.node-version](../../.node-version) に合わせてください。依存関係と npm / Spago のロックファイルはリポジトリ全体で共有します。

リポジトリのルートで依存関係をインストールし、このアプリのディレクトリへ移動します。

```sh
npm ci
cd apps/eventual-calculator
```

Spago の開発依存の脆弱性対策として、ルートの `overrides` で `tar` と `glob` を修正版に固定しています。Spago 1.0.6 の実行ファイルにも旧コードが内包されているため、`postinstall` の `scripts/setup-spago.cjs` でアーカイブ展開とドキュメント検索用 glob の呼び出しを修正版へ切り替えます。`npm ci --ignore-scripts` を使う場合は、利用前にルートで `npm run postinstall` を実行してください。Spago 更新時には、上流の修正を確認してこの補正と `overrides` を見直してください。

2026年12月19日時点では、PureScript インストーラー 0.4.0 が使う `tar` 7 に対する high の監査指摘が1件残ります。`tar` 8 はストリーム API と同期 API に互換性がなく、インストーラーへ強制適用すると新規インストールが壊れるため、上記の固定対象から除外しています。インストーラーの対応版が出たら依存を更新して再監査してください。この依存はブラウザへ配信するアプリには含まれません。

以下のコマンドは、このアプリのディレクトリで実行します。

## 開発・テスト・ビルド

```sh
npm run dev      # 初回ビルドと開発サーバーの起動
npm test         # 単体テストとプロパティテスト
npm run build    # 本番用ファイルを dist/ に出力
npm run preview  # dist/ をローカルで確認
```

ビルド済みの `dist/` の描画・計算・読み取りは Chromium で確認します。

```sh
npx playwright install chromium # 初回のみ（Linux CI は --with-deps も指定）
npm run build
npm run test:smoke
```

開発中は `.purs` とソース内の FFI `.js` を監視し、ビルド成功後に画面を再読み込みします。終了は `Ctrl+C` です。

ルートから特定のアプリを実行する場合は、`npm run dev -w apps/eventual-calculator` のように指定します。ルートの `npm test` と `npm run build` は全アプリを対象にします。整形はルートで `npm run format`、確認だけなら `npm run format:check` を実行します。

## Cloudflare Workers へのデプロイ

[wrangler.jsonc](wrangler.jsonc) の `name` とデプロイ先アカウントを確認してください。`dist/` を静的アセットとして配信します。

```sh
npm run workers:dev    # Workers のローカル環境で確認
npm run workers:check  # dry-run（アップロードなし）
npm run workers:validate # ビルド済み dist/ の dry-run
npx wrangler login    # 初回の認証
npm run workers:deploy # workers.dev に公開
```

`workers:validate` 以外の `workers:*` は最初に本番ビルドを行います。CI は Windows / Linux でテストとビルド、Linux で整形確認・ブラウザのスモークテスト・Workers の dry-run・TLC のモデル検査を行います。自動デプロイは行いません。
