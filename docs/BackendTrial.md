# GodotからSupabase・Firebaseへ直接送る

[BackendDemo.tscn](../Examples/BackendDemo.tscn) を使います。空の試験プロジェクトで、まずSupabaseだけ、次にFirebaseだけを試します。JavaScriptや追加SDKは不要です。

**すでにWriteと出ている場合は認証済みです。** 入力済みの画面を閉じず、各社の3番から進めてください。設定済みのテーブルや独自ルールは上書きしないでください。

<a id="supabase"></a>
## Supabase

1. Dashboardでテストプロジェクトを開き、**Connect** または **Project Settings → API Keys** からProject URLとPublishable key（`sb_publishable_…`）を控えます。Data APIが有効で、publicが公開対象であることを確認します。
2. **Authentication → Sign In / Providers** で匿名サインインを有効にして保存します。以下はCAPTCHAが必須でない試験環境用です。
3. **Table Editor** の public に novelica_trial がなければ、**SQL Editor → New query** に下のSQLを全部貼り、**Run** を1回押します。[コピー用SQL](SupabaseTrial.sql)

```sql
create table public.novelica_trial (
  owner_id uuid not null default auth.uid(),
  run_id text not null,
  event text not null check (event = 'block_started'),
  segment_id text not null,
  block_id text not null,
  created_at timestamptz not null default now(),
  primary key (owner_id, run_id)
);
alter table public.novelica_trial enable row level security;
revoke all on public.novelica_trial from public, anon, authenticated;
grant insert (run_id, event, segment_id, block_id)
  on public.novelica_trial to authenticated;
create policy trial_insert on public.novelica_trial
  for insert to authenticated with check (owner_id = auth.uid());
```

4. GodotでBackendDemoをF6で起動し、SupabaseだけON。Project URLとPublishable keyを入力し、**Send to Enabled Services** を押します。
5. OKが出たら **Table Editor → public → novelica_trial** を更新し、run_idが画面と一致する行を確認します。Write 404が続く場合は接続先のプロジェクトとData APIのpublic公開設定を確認します。

<a id="firebase"></a>
## Firebase

1. Firebase Consoleのプロジェクト設定でWebアプリ（`</>`）を登録し、SDK設定の `firebaseConfig` を控えます。
2. **Authentication → Sign-in method** で **Anonymous** を有効化します。
3. **構築 → Firestore Database** を開きます。未作成なら **データベースを作成** からStandard、IDは (default)、ロケーションを選び、本番モードで作成します。**ルール** タブで、空の試験プロジェクトの初期ルールを下記に置き換えて **公開** します。[コピー用ルール](FirestoreTrial.rules)

```text
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /trial_users/{uid}/novelica_trial/{run} {
      allow create: if request.auth != null && request.auth.uid == uid
        && request.resource.data.keys().hasOnly(['run_id','event','segment_id','block_id'])
        && request.resource.data.run_id == run
        && request.resource.data.event == 'block_started'
        && request.resource.data.segment_id is string
        && request.resource.data.block_id is string;
    }
  }
}
```

4. BackendDemoでFirebaseだけON。firebaseConfigのprojectIdとapiKeyを入力し、**Send to Enabled Services** を押します。
5. OKが出たら **Firestore Database → データ → trial_users → 表示された利用者ID → novelica_trial** を開き、run_idと同名の文書を確認します。Write 403が続く場合はプロジェクトID、ルールの公開先、Firestore APIの有効化を確認します。

## 再試験

両社をONにして同じデータを送れます。成功済みの送信先はスキップします。両方に再送する場合だけ **New Run ID** を押します。管理者キーは不要です。終了すると接続情報は消えます。試験用データと匿名ユーザーはサービス側で削除してください。

[ブラウザSDKを試す場合の別手順](BackendWeb.md)
