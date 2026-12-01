# Yumoji TODOS

## 后续路线图

- [ ] 开启 SwiftData + CloudKit 用户私有 iCloud 同步（配置 iCloud Container 与同步状态提示）
- [ ] 多主体点选（画面中有多个人/物体时允许点选单个主体抠图）
- [ ] 贴纸整理与元数据编辑（标题、备注、标签、收藏、按拍摄日期浏览与搜索）
- [ ] 可选 AI 整理入口（自动补全元数据、智能分类与可视化整理）
- [ ] 确认 `docs/api.md` 中的待定项（每日额度、时区、429 `Retry-After`、非食物是否计额度、超时时间、请求体格式）
- [ ] 确定接入节奏：
  - [ ] 方案 A：等待独立后端 `POST https://yumoji.yuler.dev/api/v1/analyze` 就绪后，实现真实 `FoodAnalyzing` 客户端并替换 `MockFoodAnalyzer`
  - [ ] 方案 B（可选，用于提前真机实测）：临时接入云端视觉模型（如 DeepSeek `deepseek-flash` 或千问 `qwen3-vl-plus`）验证菜名、热量、简介识别质量
- [ ] 生成并持久化匿名 `X-Device-Id`（UUID），完善 `429` 等错误提示与重试交互
