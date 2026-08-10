# 朱苏桌面宠物（Zhu-Su Desktop Pet）

一个会"活"在桌面上的 **AI 情感陪伴宠物**：朱志鑫和苏新皓站在你的桌面上，陪你学习、督促你打卡、跟你聊天。

> 通过产品，给每个情绪一个可以安放的地方。🫶

![桌面宠物界面](docs/screenshot.png)

## ✨ 功能

- 🐾 透明置顶悬浮窗口，两个小人"站"在桌面上，可拖动、可躲猫猫
- 👆 戳一戳有反应（跳跃、冒爱心、说话气泡），长期好感度养成
- 💬 AI 对话：接大模型，记得你的打卡习惯和自我介绍
- 📅 习惯打卡（背单词/早睡/锻炼/喝水）+ 定时提醒
- 💬 微信推送：企业微信群机器人 / 微信测试号模板消息
- 🌤️ 天气问候 + 🔊 可选语音（微软神经语音）+ 🎭 丰富动作动画

## 🚀 运行

需要：Node.js（Electron 运行时）+ 本地静态服务器。

```bash
cd pet-app
npm install          # 安装 Electron
```

然后双击 `start-pet-float.cmd`（会自动启动本地服务并打开悬浮宠物窗口）。

也可以用浏览器访问完整功能页：启动 `serve_pet.ps1` 后打开 `http://127.0.0.1:8898`。

## ⚙️ 配置（可选）

- **真人照片**：把照片命名为 `朱志鑫.png` / `苏新皓.png` 放进项目根目录（没有则自动使用卡通形象）
- **AI 对话**：复制 `ai_config.example.json` 为 `ai_config.json`，填入 DeepSeek API Key
- **微信提醒**：复制 `wechat/config.example.json` 为 `wechat/config.json`，填入测试号 / 企业微信机器人配置
- **习惯记忆**：网页「设置」里填写"让 AI 了解你"，聊天时它会结合你的习惯督促你

## 🔒 隐私说明

- API Key、微信密钥等敏感信息只在本地 `ai_config.json` / `wechat/config.json` 中，**不会**提交到仓库（已用 `.gitignore` 排除）
- 聊天记录只存本地浏览器

## 🛠️ 技术栈

Electron · HTML/CSS/JS · DeepSeek API · edge-tts · 企业微信/微信测试号 · PowerShell
