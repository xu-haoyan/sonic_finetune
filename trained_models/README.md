# 模型目录

```text
trained_models/
├── official/
│   └── sonic_release/
│       ├── config.yaml
│       ├── last.pt
│       └── README.md
└── finetuned/
    └── sonic_custom_1_5_8_ft_gpu7_676/
        ├── config.yaml
        ├── meta.yaml
        ├── model_step_000300.pt
        └── README.md
```

- `official/sonic_release`：官方 SONIC checkpoint，训练 step 41550。
- `finetuned/sonic_custom_1_5_8_ft_gpu7_676`：在自定义 1/5/8 数据上微调的 checkpoint，训练 step 300。
- 两份 `config.yaml` 是 checkpoint 的原始训练配置，保留其中的历史路径用于溯源；评估脚本会在命令行覆盖本机数据路径。

## 公平评估

两类模型都使用同一套 676 条动作、`g1` encoder、相同 termination 和关闭 observation corruption。结果分别写入 `logs_eval/custom_1_5_8/official/...` 与 `logs_eval/custom_1_5_8/finetuned/...`。

```bash
# 分别运行
bash scripts/eval_custom_1_5_8_checkpoints.sh official
bash scripts/eval_custom_1_5_8_checkpoints.sh finetuned

# 顺序运行两者并生成 comparison.md
bash scripts/eval_custom_1_5_8_checkpoints.sh all
```

常用覆盖项：

```bash
GPU_ID=0 NUM_ENVS=128 PYTHON_BIN=/path/to/python \
  bash scripts/eval_custom_1_5_8_checkpoints.sh all
```

每个模型的完整指标保存在 `metrics/metrics_eval.json`。比较报告关注全量动作的 `success_rate`、`progress_rate`、`mpjpe_l` 和 `mpjpe_g`；只看成功动作的 MPJPE 会产生幸存者偏差。

官方与微调 checkpoint 都通过 Git LFS 跟踪；新机器同步后运行 `git lfs pull` 下载完整权重。
