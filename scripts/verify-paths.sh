#!/bin/bash
# ============ YeDall 3.0 路径验证脚本 ============
# 用途：验证三端开发路径配置是否正确

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  🔍 YeDall 3.0 路径配置验证工具${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# 定义路径（脚本所在仓库根目录，勿写死本机绝对路径）
YEDALL_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FLUTTER_PATH="$YEDALL_ROOT/frontend/yedall-flutter"
MINIPROGRAM_PATH="$YEDALL_ROOT/frontend/yedall-miniprogram"
HARMONYOS_PATH="$YEDALL_ROOT/frontend/yedall-harmonyos"
BACKEND_PATH="$YEDALL_ROOT/backend"
INFRA_PATH="$YEDALL_ROOT/infra"

# 计数器
PASS=0
FAIL=0

# 验证函数
check_path() {
    local name=$1
    local path=$2
    local type=$3  # file 或 dir
    
    if [ "$type" = "dir" ]; then
        if [ -d "$path" ]; then
            echo -e "${GREEN}✓${NC} $name: $path"
            ((PASS++))
            return 0
        else
            echo -e "${RED}✗${NC} $name: $path ${RED}(目录不存在)${NC}"
            ((FAIL++))
            return 1
        fi
    elif [ "$type" = "file" ]; then
        if [ -f "$path" ]; then
            echo -e "${GREEN}✓${NC} $name: $path"
            ((PASS++))
            return 0
        else
            echo -e "${RED}✗${NC} $name: $path ${RED}(文件不存在)${NC}"
            ((FAIL++))
            return 1
        fi
    fi
}

echo -e "${YELLOW}[1/4] 验证项目根目录...${NC}"
check_path "项目根目录" "$YEDALL_ROOT" "dir"
echo ""

echo -e "${YELLOW}[2/4] 验证三端路径...${NC}"
check_path "📱 Flutter 项目" "$FLUTTER_PATH" "dir"
check_path "⚡ 微信小程序" "$MINIPROGRAM_PATH" "dir"
check_path "🔷 HarmonyOS 项目" "$HARMONYOS_PATH" "dir"
echo ""

echo -e "${YELLOW}[3/4] 验证后端和基础设施...${NC}"
check_path "⚙️  Rust 后端" "$BACKEND_PATH" "dir"
check_path "🐳 Docker 配置" "$INFRA_PATH" "dir"
check_path "📄 Docker Compose" "$INFRA_PATH/docker/docker-compose.yml" "file"
echo ""

echo -e "${YELLOW}[4/4] 验证环境配置...${NC}"
check_path ".env 文件" "$YEDALL_ROOT/.env" "file"
check_path "VS Code 配置" "$YEDALL_ROOT/.vscode/settings.json" "file"
check_path "工作区配置" "$YEDALL_ROOT/YeDall3.0.1.code-workspace" "file"
echo ""

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  📊 验证结果${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}通过: $PASS${NC}"
echo -e "${RED}失败: $FAIL${NC}"
echo ""

if [ $FAIL -eq 0 ]; then
    echo -e "${GREEN}✅ 所有路径配置正确！可以开始三端协同开发。${NC}"
    echo ""
    echo -e "${YELLOW}快速开始:${NC}"
    echo "  cdyedall       # 跳转到项目根目录"
    echo "  cdflutter      # 跳转到 Flutter 项目"
    echo "  cdmini         # 跳转到小程序项目"
    echo "  cdharmony      # 跳转到 HarmonyOS 项目"
    echo "  yedall-status  # 查看三端开发状态"
    exit 0
else
    echo -e "${RED}❌ 发现 $FAIL 个配置问题，请检查上述路径。${NC}"
    echo ""
    echo -e "${YELLOW}修复建议:${NC}"
    echo "  1. 确认所有项目目录已正确创建"
    echo "  2. 运行 'source ~/.zshrc' 重载 Shell 配置"
    echo "  3. 复制 .env.example 为 .env 并填写配置"
    exit 1
fi
