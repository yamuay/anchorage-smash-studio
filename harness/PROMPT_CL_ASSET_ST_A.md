# CL-ASSET — 素材トラック（copy to Claude Code）

正本: Vault `49_素材起点_アンカレ・スマブラ実装設計.md`  
Harness: `HARNESS_CLAUDE.md`・`docs/ENV_SETUP.md`  
Studio MCP: `studio_id` = `59288f4a-bf7f-4407-805f-8b807b4bd882`（HANDOFF 正本）

**1 session = 1 `AST-*` id.** 編集: `assets/**`・`src/**`（統合 id のみ）・`progress.md`。`passes` は人間 Play 後のみ。

---

## AST-MAT-001

```text
feature id: AST-MAT-001 のみ

読む: docs/MANIFEST_SCHEMA.md・Vault 調査/01_PBR・05_ジム福岡ツール選定

1. assets/textures/gym/ に CC0 4 セット（ゴム床・コンクリ・木ロビー・金属）
2. assets/manifest.json の material_variants[] を更新（出典 URL 必須）
3. src/shared/MaterialCatalog.luau を新規 — Roblox 名定数のみ（ロジックなし）
4. progress.md に Studio SurfaceAppearance 手順 5 行
5. Studio MCP（Edit）: `generate_material` で試作可。結果は manifest に記録

禁止: P1-SMASH・Config.WORLD 変更・商標テクスチャ・`generate_mesh` を本番アセットにしない
```

## AST-MAT-002

```text
feature id: AST-MAT-002

1. ブランド色 #40CCC0 / #FFD700 を Decal または Neon 板で定義（ロゴ画像なし）
2. manifest に追記
```

## AST-LIT-201

```text
feature id: AST-LIT-201

既存: EnvironmentLighting.luau・LobbyShell.luau（P0 相当）

1. Config.LIGHTING と AST-MAT の床材質を突合
2. manifest に studio_models プレースホルダ（GymLobby 前）
3. docs/P0_ENVIRONMENT_ART.md の AC を progress にチェックリスト化
4. 不足があれば LobbyShell のみ最小修正

禁止: GymLobby メッシュ組み込み（次 id）
```

## AST-MESH-101

```text
feature id: AST-MESH-101

1. assets/meshes/st_a/st_a_ring.fbx — Z-Ring 5.25m 相当（48_ 写経）
2. ピラー 3〜4・ロープ円柱を含めるか分割を progress に記録
3. manifest meshes[] に tri_count・size_studs

Blender export: FBX・Z-up・Scale 1m
```

## AST-MESH-102

```text
feature id: AST-MESH-102

1. assets/meshes/st_a/st_a_glass_shell.fbx — 正面ガラス 6 枚相当
2. 壁シェル薄板（当たりは別 Part 予定）
```

## AST-STU-201

```text
feature id: AST-STU-201

1. Studio 手順: ReplicatedStorage.Assets.GymLobby Model 階層を progress に文書化
2. manifest studio_models[] に mesh id 参照
3. MeshPart に AST-MAT の MaterialVariant / SurfaceAppearance を適用
4. Rojo では Model は手動保存可 — パスと子名を DESIGN に追記提案（docs のみ Claude 可）

禁止: WorldBuilder の Prompt 座標変更（INT-201）
```

## AST-INT-201

```text
feature id: AST-INT-201

1. GymLobbyLoader + StageColliderBuilder（SmashStageBuilder 改名可）に分離
2. WorldBuilder: 見た目は Model PivotTo、Collider・ProximityPrompt のみ生成
3. モンコン位置を 48_ / Config.WORLD_CLUSTER と突合

受入: clusterControl スクショと角度メモ（progress）
```

## AST-MESH-301 → AST-INT-301（M2）

```text
順に 1 id ずつ: AST-MESH-301 → AST-STU-301 → AST-INT-301

- TSV 座標正本（CLUSTER_WORLD_PARITY.md）
- ヒーロー 5 棟 + 箱 LOD 43
- 敷居 z・歩道 29×7.5m・KillPlane
```

## AST-INT-201 完了後 — CL-1

`41` の **CL-1** で `P1-SMASH-001` から（1 id ずつ）。