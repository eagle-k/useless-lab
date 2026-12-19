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

[wrangler.jsonc](wrangler.jsonc) の設定で、`dist/` を静的アセットとして workers.dev から配信します。

### 自動デプロイ

[CI](../../.github/workflows/ci.yml) は Windows / Linux でテストとビルド、Linux で整形確認・ブラウザのスモークテスト・Workers の dry-run・TLC のモデル検査を行います。全アプリでこれらがすべて成功した場合だけ、Linux でビルドした `dist/` をアプリごとにそのまま配信します。デプロイ時に再ビルドはしません。

| きっかけ                   | 配信先                                                                                     | 配信後                                             |
| -------------------------- | ------------------------------------------------------------------------------------------ | -------------------------------------------------- |
| `main` への push           | 本番（`production` 環境）。アプリごとに同時に1件ずつ実行                                   | 本番 URL でスモークテスト                          |
| 同じリポジトリからの PR    | プレビュー版（`preview` 環境）。`pr-<番号>-eventual-calculator.<サブドメイン>.workers.dev` | PR に URL をコメントし、プレビューでスモークテスト |
| フォーク・Dependabot の PR | なし（シークレットを渡さないため CI のみ）                                                 | —                                                  |

プレビュー版は本番のトラフィックに影響しません。同じ PR への push では同じ URL が新しい版を指し、PR のコメントもアプリごとに1件を更新し続けます。

本番のスモークテストが失敗しても、デプロイは取り消されません。ジョブの概要に表示される手順に従い、`npx wrangler rollback` で直前の版に戻してください。

### 初回の設定

1. Cloudflare のダッシュボードで Workers を一度開き、アカウントの workers.dev サブドメインを登録します。CI からは登録できません。
2. Cloudflare で API トークンを作成します。テンプレート「Edit Cloudflare Workers」を使い、対象アカウントを1つに限定してください。
3. GitHub のリポジトリ設定で、次の値を登録します。

   | 種類                | 名前                    | 登録先                                                     |
   | ------------------- | ----------------------- | ---------------------------------------------------------- |
   | Environment secret  | `CLOUDFLARE_API_TOKEN`  | `production` と `preview` の両方                           |
   | Repository variable | `CLOUDFLARE_ACCOUNT_ID` | リポジトリ（ダッシュボードの Workers 概要に表示される ID） |

4. `production` 環境の「Deployment branches and tags」を `main` のみに制限します。承認を挟みたい場合は「Required reviewers」も設定します。
5. `main` に push して、本番に一度デプロイします。`preview_urls` の設定はこのデプロイで有効になるため、PR のプレビューはその後から使えます。

### 手動での操作

```sh
npm run workers:dev      # Workers のローカル環境で確認
npm run workers:check    # dry-run（アップロードなし）
npm run workers:validate # ビルド済み dist/ の dry-run
npx wrangler login       # 初回の認証
npm run workers:deploy   # 手元から本番に公開（通常は CI に任せる）
npx wrangler rollback    # 直前の版に戻す
```

`workers:validate` 以外の `workers:*` は最初に本番ビルドを行います。デプロイ済みのサイトにスモークテストを行う場合は、`SMOKE_BASE_URL=<URL> npm run test:smoke` を実行します。
