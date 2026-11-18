# assets/manifest.json — スキーマ（v1）

Vault 正本: `obsidian/.../アンカレ・スマブラ/要件_設計/49_素材起点_アンカレ・スマブラ実装設計.md`

## ルート

| フィールド | 型 | 必須 | 説明 |
|------------|-----|:---:|------|
| `schema_version` | number | ✓ | 常に **1** |
| `project` | string | ✓ | `anchorage-smash-studio` |
| `updated_at` | string \| null | ✓ | ISO8601（Asia/Tokyo）または null |
| `material_variants` | array | ✓ | Roblox MaterialVariant 定義 |
| `meshes` | array | ✓ | FBX/OBJ 等 |
| `decals` | array | ○ | AST-MAT-002 ブランド単色 PNG（`roblox_asset_ids` 付き） |
| `studio_models` | array | ○ | `ReplicatedStorage.Assets` 階層メモ |

## material_variants[]

| フィールド | 型 | 必須 |
|------------|-----|:---:|
| `id` | string | ✓ | 例 `AST-MAT-001-rubber-floor` |
| `feature_id` | string | ✓ | `AST-MAT-001` |
| `roblox_name` | string | ✓ | Studio 上の名前（英数字） |
| `base_material` | string | ✓ | `Rubber` / `Concrete` 等 |
| `texture_paths` | object | ✓ | `albedo` `normal` `roughness` `metalness`（相対 `assets/`） |
| `source` | object | ✓ | `url` `license`（CC0 等）`retrieved_at` |
| `notes` | string | ○ | 色味・UV 注意 |
| `roblox_asset_ids` | object | ○ | 各マップの `rbxassetid://…`（Studio 適用後に記入） |
| `studs_per_tile` | number | ○ | MaterialVariant タイル |
| `studio_applied` | string | ○ | 適用日・手段メモ |

## decals[]（v1 拡張・AST-MAT-002）

| フィールド | 型 | 必須 |
|------------|-----|:---:|
| `id` | string | ✓ |
| `feature_id` | string | ✓ |
| `path` | string | ✓ | `textures/brand/*.png` |
| `roblox_asset_id` | string | ○ | アップロード後 |
| `source` | object | ✓ | `author` `license`（自作 CC0 等） |
| `notes` | string | ○ | ロゴ・文字なし等 |

## meshes[]

| フィールド | 型 | 必須 |
|------------|-----|:---:|
| `id` | string | ✓ |
| `feature_id` | string | ✓ |
| `path` | string | ✓ | 例 `meshes/st_a/st_a_ring.fbx` |
| `cluster_ref` | string | ○ | 例 `Z-Ring 5.25m` |
| `size_m` | object | ○ | `x` `y` `z` メートル |
| `size_studs` | object | ○ | 1m ≒ 3.571 studs |
| `tri_count` | number | ○ | モバイル上限レビュー用 |
| `source` | object | ✓ | `author` `license` |
| `collision` | string | ✓ | `separate`（当たりは Luau Part）\| `mesh` |

## studio_models[]

| フィールド | 型 | 必須 |
|------------|-----|:---:|
| `id` | string | ✓ |
| `feature_id` | string | ✓ |
| `replicated_path` | string | ✓ | 例 `ReplicatedStorage.Assets.GymLobby` |
| `manifest_mesh_ids` | string[] | ✓ | 含む mesh id |
| `pivot_cluster_origin` | boolean | ✓ | Cluster 原点に合わせるか |

## 例（最小）

```json
{
  "schema_version": 1,
  "project": "anchorage-smash-studio",
  "updated_at": null,
  "material_variants": [],
  "meshes": [],
  "studio_models": []
}
```