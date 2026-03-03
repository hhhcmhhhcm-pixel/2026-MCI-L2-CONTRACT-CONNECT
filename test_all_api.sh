#!/bin/bash
# ================================================================
# 全覆盖API测试脚本 v2 - 收入分成融资协商平台
# 覆盖全部55个API端点
# ================================================================

BASE="http://localhost:3000"
PASS=0
FAIL=0
SKIP=0
TOTAL=0
RESULTS=""
START_TIME=$(date +%s)

# 颜色
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# 全局变量 - 测试间共享
AUTH_TOKEN=""
USER_ID=""
INVITE_CODE=""
SIGN_ID=""
SIGNER_ID=""
CUSTOM_TPL_ID=""
TEST_TS=$(date +%s)
TEST_USER="testuser_${TEST_TS}"
TEST_EMAIL="test_${TEST_TS}@api.com"

# ================================================================
# 测试辅助函数
# ================================================================
run_test() {
  local test_num=$1
  local group=$2
  local name=$3
  local method=$4
  local url=$5
  local data=$6
  local expected_check=$7
  local timeout=${8:-30}
  local extra_headers=${9:-""}

  TOTAL=$((TOTAL + 1))
  
  # 构建curl命令
  local curl_args="-s -w '\n%{http_code}' --max-time $timeout"
  
  if [ -n "$extra_headers" ]; then
    curl_args="$curl_args -H '$extra_headers'"
  fi
  
  if [ "$method" = "GET" ]; then
    local response
    if [ -n "$extra_headers" ]; then
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -H "$extra_headers" "$url" 2>/dev/null)
    else
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" "$url" 2>/dev/null)
    fi
  elif [ "$method" = "DELETE" ]; then
    if [ -n "$extra_headers" ]; then
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X DELETE -H "$extra_headers" "$url" 2>/dev/null)
    else
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X DELETE "$url" 2>/dev/null)
    fi
  elif [ "$method" = "POST" ]; then
    if [ -n "$extra_headers" ]; then
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X POST -H "Content-Type: application/json" -H "$extra_headers" -d "$data" "$url" 2>/dev/null)
    else
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X POST -H "Content-Type: application/json" -d "$data" "$url" 2>/dev/null)
    fi
  elif [ "$method" = "PUT" ]; then
    if [ -n "$extra_headers" ]; then
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X PUT -H "Content-Type: application/json" -H "$extra_headers" -d "$data" "$url" 2>/dev/null)
    else
      response=$(curl -s -w '\n%{http_code}' --max-time "$timeout" -X PUT -H "Content-Type: application/json" -d "$data" "$url" 2>/dev/null)
    fi
  fi
  
  # 分离body和status code
  local http_code=$(echo "$response" | tail -1)
  local body=$(echo "$response" | sed '$d')

  # 检查是否超时
  if [ -z "$http_code" ] || [ "$http_code" = "000" ]; then
    FAIL=$((FAIL + 1))
    printf "${RED}  [%02d] FAIL${NC} [%s] %s → 超时/无响应\n" "$test_num" "$group" "$name"
    RESULTS="${RESULTS}\n| ${test_num} | ${group} | ${name} | ${method} | FAIL | 超时/无响应 |"
    return 1
  fi
  
  # 执行期望检查
  local check_result
  eval "$expected_check" 2>/dev/null
  check_result=$?
  
  if [ $check_result -eq 0 ]; then
    PASS=$((PASS + 1))
    printf "${GREEN}  [%02d] PASS${NC} [%s] %s → HTTP %s\n" "$test_num" "$group" "$name" "$http_code"
    RESULTS="${RESULTS}\n| ${test_num} | ${group} | ${name} | ${method} | PASS | HTTP ${http_code} |"
    return 0
  else
    FAIL=$((FAIL + 1))
    local short_body=$(echo "$body" | head -c 120)
    printf "${RED}  [%02d] FAIL${NC} [%s] %s → HTTP %s | %s\n" "$test_num" "$group" "$name" "$http_code" "$short_body"
    RESULTS="${RESULTS}\n| ${test_num} | ${group} | ${name} | ${method} | FAIL | HTTP ${http_code} - ${short_body} |"
    return 1
  fi
}

echo ""
echo "================================================================"
echo "  全覆盖 API 测试 v2 - 收入分成融资协商平台"
echo "  目标: 55 个端点全覆盖"
echo "  时间: $(date '+%Y-%m-%d %H:%M:%S')"
echo "================================================================"
echo ""

# ================================================================
# 第1组: 模板管理 (4个端点)
# ================================================================
echo -e "${CYAN}━━━ 1. 模板管理 API (4 tests) ━━━${NC}"

# 1.1 获取模板列表
run_test 1 "模板" "GET /api/templates - 获取模板列表" \
  "GET" "$BASE/api/templates" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "concert"'

# 1.2 获取单个模板(有效ID)
run_test 2 "模板" "GET /api/templates/:id - 获取演唱会模板" \
  "GET" "$BASE/api/templates/concert" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "modules"'

# 1.3 获取单个模板(无效ID) → 404
run_test 3 "模板" "GET /api/templates/:id - 无效ID返回404" \
  "GET" "$BASE/api/templates/nonexistent-template" "" \
  '[ "$http_code" = "404" ] && echo "$body" | grep -q "not found"'

# 1.4 获取存储状态
run_test 4 "模板" "GET /api/storage/status - 存储状态" \
  "GET" "$BASE/api/storage/status" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "mode"'

echo ""

# ================================================================
# 第2组: 项目管理 (5个端点)
# ================================================================
echo -e "${CYAN}━━━ 2. 项目管理 API (5 tests) ━━━${NC}"

# 2.1 获取项目列表(无D1时返回local模式)
run_test 5 "项目" "GET /api/projects - 获取项目列表" \
  "GET" "$BASE/api/projects" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "mode"'

# 2.2 创建项目(无D1时返回local模式但仍200)
run_test 6 "项目" "POST /api/projects - 创建项目" \
  "POST" "$BASE/api/projects" \
  '{"id":"proj_test_001","name":"测试项目","templateId":"concert","status":"negotiating","params":{},"createdAt":"2026-02-25T00:00:00Z","updatedAt":"2026-02-25T00:00:00Z"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "projectId"'

# 2.3 更新项目
run_test 7 "项目" "PUT /api/projects/:id - 更新项目" \
  "PUT" "$BASE/api/projects/proj_test_001" \
  '{"name":"更新后的项目","status":"completed","params":{},"updatedAt":"2026-02-25T01:00:00Z"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "mode"'

# 2.4 删除项目
run_test 8 "项目" "DELETE /api/projects/:id - 删除项目" \
  "DELETE" "$BASE/api/projects/proj_test_001" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "mode"'

# 2.5 批量同步
run_test 9 "项目" "POST /api/projects/sync - 批量同步" \
  "POST" "$BASE/api/projects/sync" \
  '{"projects":[{"id":"p1","name":"同步项目","templateId":"concert","status":"draft","params":{},"createdAt":"2026-02-25","updatedAt":"2026-02-25"}]}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success"'

echo ""

# ================================================================
# 第3组: 用户认证 (10个端点)
# ================================================================
echo -e "${CYAN}━━━ 3. 用户认证 API (10 tests) ━━━${NC}"

# 3.1 注册(必填字段缺失) → 400
run_test 10 "认证" "POST /api/auth/register - 缺字段返回400" \
  "POST" "$BASE/api/auth/register" \
  '{"username":""}' \
  '[ "$http_code" = "400" ]'

# 3.2 正常注册
REGISTER_RESP=$(curl -s --max-time 10 -X POST -H "Content-Type: application/json" \
  -d "{\"username\":\"$TEST_USER\",\"email\":\"$TEST_EMAIL\",\"password\":\"Pass123!\",\"displayName\":\"测试用户V2\",\"defaultRole\":\"investor\",\"company\":\"测试公司\",\"title\":\"CTO\"}" \
  "$BASE/api/auth/register")
AUTH_TOKEN=$(echo "$REGISTER_RESP" | grep -o '"token":"[^"]*"' | head -1 | cut -d'"' -f4)
USER_ID=$(echo "$REGISTER_RESP" | grep -o '"id":"[^"]*"' | head -1 | cut -d'"' -f4)

if [ -n "$AUTH_TOKEN" ] && echo "$REGISTER_RESP" | grep -q '"success":true'; then
  PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1))
  printf "${GREEN}  [10] PASS${NC} [认证] POST /api/auth/register - 正常注册 → token=$AUTH_TOKEN\n"
  RESULTS="${RESULTS}\n| 10 | 认证 | 正常注册 | POST | PASS | 获取token |"
else
  FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1))
  printf "${RED}  [10] FAIL${NC} [认证] POST /api/auth/register - 正常注册\n"
  RESULTS="${RESULTS}\n| 10 | 认证 | 正常注册 | POST | FAIL | 注册失败 |"
fi

# 3.3 重复注册 → 400
run_test 11 "认证" "POST /api/auth/register - 重复用户名400" \
  "POST" "$BASE/api/auth/register" \
  "{\"username\":\"$TEST_USER\",\"email\":\"diff@api.com\",\"password\":\"Pass123!\"}" \
  '[ "$http_code" = "400" ] && echo "$body" | grep -q "已被注册"'

# 3.4 重复邮箱注册 → 400
run_test 12 "认证" "POST /api/auth/register - 重复邮箱400" \
  "POST" "$BASE/api/auth/register" \
  "{\"username\":\"diffuser\",\"email\":\"$TEST_EMAIL\",\"password\":\"Pass123!\"}" \
  '[ "$http_code" = "400" ] && echo "$body" | grep -q "已被注册"'

# 3.5 登录(错误密码) → 401
run_test 13 "认证" "POST /api/auth/login - 错误密码401" \
  "POST" "$BASE/api/auth/login" \
  "{\"username\":\"$TEST_USER\",\"password\":\"wrong\"}" \
  '[ "$http_code" = "401" ] && echo "$body" | grep -q "密码错误"'

# 3.6 登录(不存在用户) → 401
run_test 14 "认证" "POST /api/auth/login - 不存在用户401" \
  "POST" "$BASE/api/auth/login" \
  '{"username":"ghost_user","password":"abc"}' \
  '[ "$http_code" = "401" ] && echo "$body" | grep -q "不存在"'

# 3.7 正常登录
run_test 15 "认证" "POST /api/auth/login - 正常登录" \
  "POST" "$BASE/api/auth/login" \
  "{\"username\":\"$TEST_USER\",\"password\":\"Pass123!\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "登录成功"'

# 3.8 获取当前用户(带token)
run_test 16 "认证" "GET /api/auth/me - 带token获取用户" \
  "GET" "$BASE/api/auth/me" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success.*true"' \
  10 "Authorization: Bearer $AUTH_TOKEN"

# 3.9 获取当前用户(无token) → 401
run_test 17 "认证" "GET /api/auth/me - 无token返回401" \
  "GET" "$BASE/api/auth/me" "" \
  '[ "$http_code" = "401" ] && echo "$body" | grep -q "未登录"'

# 3.10 更新个人信息
run_test 18 "认证" "PUT /api/auth/profile - 更新信息" \
  "PUT" "$BASE/api/auth/profile" \
  '{"displayName":"更新后的名字","bio":"投资人简介","company":"新公司"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已更新"' \
  10 "Authorization: Bearer $AUTH_TOKEN"

# 3.11 更新个人信息(无token) → 401
run_test 19 "认证" "PUT /api/auth/profile - 无token返回401" \
  "PUT" "$BASE/api/auth/profile" \
  '{"displayName":"hack"}' \
  '[ "$http_code" = "401" ]'

# 3.12 获取我的统计
run_test 20 "认证" "GET /api/auth/my-stats - 获取统计" \
  "GET" "$BASE/api/auth/my-stats" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "stats"' \
  10 "Authorization: Bearer $AUTH_TOKEN"

# 3.13 SSO回调(预留接口)
run_test 21 "认证" "GET /api/auth/sso/callback - SSO回调预留" \
  "GET" "$BASE/api/auth/sso/callback" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "integrationGuide"'

# 3.14 SSO登出(预留接口)
run_test 22 "认证" "POST /api/auth/sso/logout - SSO登出预留" \
  "POST" "$BASE/api/auth/sso/logout" '{}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "预留"'

# 3.15 同步公司用户(预留接口)
run_test 23 "认证" "POST /api/auth/sync-company-user - 同步预留" \
  "POST" "$BASE/api/auth/sync-company-user" '{}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "预留"'

echo ""

# ================================================================
# 第4组: 协作功能 (5个端点)
# ================================================================
echo -e "${CYAN}━━━ 4. 协作功能 API (5 tests) ━━━${NC}"

# 4.1 生成邀请链接
INVITE_RESP=$(curl -s --max-time 10 -X POST -H "Content-Type: application/json" \
  -d '{"role":"editor","expireHours":48,"creatorName":"Sam","projectName":"测试协作项目"}' \
  "$BASE/api/projects/proj_test_001/invite")
INVITE_CODE=$(echo "$INVITE_RESP" | grep -o '"inviteCode":"[^"]*"' | cut -d'"' -f4)

if [ -n "$INVITE_CODE" ] && echo "$INVITE_RESP" | grep -q '"success":true'; then
  PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1))
  printf "${GREEN}  [24] PASS${NC} [协作] POST /api/projects/:id/invite - 生成邀请 → code=$INVITE_CODE\n"
  RESULTS="${RESULTS}\n| 24 | 协作 | 生成邀请链接 | POST | PASS | code=${INVITE_CODE} |"
else
  FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1))
  printf "${RED}  [24] FAIL${NC} [协作] POST /api/projects/:id/invite - 生成邀请失败\n"
  RESULTS="${RESULTS}\n| 24 | 协作 | 生成邀请链接 | POST | FAIL | 无inviteCode |"
fi

# 4.2 验证邀请码
run_test 25 "协作" "GET /api/invite/:code/verify - 验证邀请码" \
  "GET" "$BASE/api/invite/$INVITE_CODE/verify" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "valid"'

# 4.3 验证无效邀请码
run_test 26 "协作" "GET /api/invite/:code/verify - 无效码" \
  "GET" "$BASE/api/invite/FAKE_CODE_123/verify" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "false"'

# 4.4 加入协作
run_test 27 "协作" "POST /api/join/:code - 加入协作" \
  "POST" "$BASE/api/join/$INVITE_CODE" \
  '{"userName":"协作者张三","userEmail":"zhangsan@test.com"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "collaborator"'

# 4.5 获取协作者列表
run_test 28 "协作" "GET /api/projects/:id/collaborators - 协作者列表" \
  "GET" "$BASE/api/projects/proj_test_001/collaborators" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "collaborators"'

# 4.6 更新协作者权限
run_test 29 "协作" "PUT /api/projects/:id/collaborators/:odId - 更新权限" \
  "PUT" "$BASE/api/projects/proj_test_001/collaborators/collab_001" \
  '{"role":"editor"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success"'

# 4.7 移除协作者
run_test 30 "协作" "DELETE /api/projects/:id/collaborators/:odId - 移除" \
  "DELETE" "$BASE/api/projects/proj_test_001/collaborators/collab_001" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已移除"'

echo ""

# ================================================================
# 第5组: 版本管理 (4个端点)
# ================================================================
echo -e "${CYAN}━━━ 5. 版本管理 API (4 tests) ━━━${NC}"

# 5.1 获取版本列表
run_test 31 "版本" "GET /api/projects/:id/versions - 版本列表" \
  "GET" "$BASE/api/projects/proj_test_001/versions" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "versions"'

# 5.2 创建版本快照
run_test 32 "版本" "POST /api/projects/:id/versions - 创建版本" \
  "POST" "$BASE/api/projects/proj_test_001/versions" \
  '{"name":"V1.0","description":"初始版本"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "versionId"'

# 5.3 回退版本(开发中)
run_test 33 "版本" "POST versions/:versionId/restore - 回退" \
  "POST" "$BASE/api/projects/proj_test_001/versions/v_12345/restore" '{}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "开发中"'

# 5.4 版本对比(开发中)
run_test 34 "版本" "GET versions/compare - 版本对比" \
  "GET" "$BASE/api/projects/proj_test_001/versions/compare?v1=v1&v2=v2" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "diff"'

echo ""

# ================================================================
# 第6组: 电子签章 (7个端点)
# ================================================================
echo -e "${CYAN}━━━ 6. 电子签章 API (7 tests) ━━━${NC}"

# 6.1 发起签署(签署人不足) → 应返回失败
run_test 35 "签章" "POST sign/initiate - 签署人不足" \
  "POST" "$BASE/api/projects/proj_test_001/sign/initiate" \
  '{"signers":[{"name":"只有一个人","role":"investor"}]}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "至少需要两位"'

# 6.2 正常发起签署
SIGN_RESP=$(curl -s --max-time 10 -X POST -H "Content-Type: application/json" \
  -d '{"signers":[{"name":"投资方-李总","email":"li@invest.com","phone":"13800001111","role":"investor"},{"name":"融资方-王总","email":"wang@biz.com","phone":"13800002222","role":"borrower"}],"projectName":"演唱会合作项目","contractHash":"hash_test_123"}' \
  "$BASE/api/projects/proj_sign_001/sign/initiate")
SIGN_ID=$(echo "$SIGN_RESP" | grep -o '"signId":"[^"]*"' | cut -d'"' -f4)
SIGNER_ID=$(echo "$SIGN_RESP" | grep -o '"id":"signer_[^"]*"' | head -1 | cut -d'"' -f4)

if [ -n "$SIGN_ID" ] && echo "$SIGN_RESP" | grep -q '"success":true'; then
  PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1))
  printf "${GREEN}  [36] PASS${NC} [签章] POST sign/initiate - 正常发起 → signId=$SIGN_ID\n"
  RESULTS="${RESULTS}\n| 36 | 签章 | 正常发起签署 | POST | PASS | signId=${SIGN_ID} |"
else
  FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1))
  printf "${RED}  [36] FAIL${NC} [签章] POST sign/initiate - 发起失败\n"
  RESULTS="${RESULTS}\n| 36 | 签章 | 正常发起签署 | POST | FAIL | 无signId |"
fi

# 6.3 查询签署状态
run_test 37 "签章" "GET sign/status - 查询签署状态" \
  "GET" "$BASE/api/projects/proj_sign_001/sign/status" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "hasSignProcess"'

# 6.4 查询未签署项目的状态
run_test 38 "签章" "GET sign/status - 无签署记录" \
  "GET" "$BASE/api/projects/no_sign_proj/sign/status" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "hasSignProcess.*false"'

# 6.5 获取签署详情
run_test 39 "签章" "GET /api/sign/:signId - 签署详情" \
  "GET" "$BASE/api/sign/$SIGN_ID" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "signers"'

# 6.6 获取不存在的签署详情
run_test 40 "签章" "GET /api/sign/:signId - 不存在" \
  "GET" "$BASE/api/sign/FAKE_SIGN_ID" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "不存在"'

# 6.7 发送签署提醒
run_test 41 "签章" "POST sign/:signId/remind - 发送提醒" \
  "POST" "$BASE/api/sign/$SIGN_ID/remind" \
  "{\"signerId\":\"$SIGNER_ID\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "提醒"'

# 6.8 更新签署人信息
run_test 42 "签章" "PUT sign/:signId/update-signer - 更新信息" \
  "PUT" "$BASE/api/sign/$SIGN_ID/update-signer" \
  "{\"signerId\":\"$SIGNER_ID\",\"name\":\"李总-更新\",\"phone\":\"13900009999\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已更新"'

# 6.9 执行签名(错误验证码)
run_test 43 "签章" "POST sign/:signId/execute - 错误验证码" \
  "POST" "$BASE/api/sign/$SIGN_ID/execute" \
  "{\"signerId\":\"$SIGNER_ID\",\"signatureData\":\"base64_sig_data\",\"verificationCode\":\"999999\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "验证码错误"'

# 6.10 正常执行签名(演示模式用123456)
run_test 44 "签章" "POST sign/:signId/execute - 正常签名" \
  "POST" "$BASE/api/sign/$SIGN_ID/execute" \
  "{\"signerId\":\"$SIGNER_ID\",\"signatureData\":\"base64_sig_data\",\"verificationCode\":\"123456\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "签署成功"'

# 6.11 取消签署(已签的不能取消 - 需要全部签完才completed)
run_test 45 "签章" "POST sign/:signId/cancel - 取消签署" \
  "POST" "$BASE/api/sign/$SIGN_ID/cancel" '{}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success"'

echo ""

# ================================================================
# 第7组: 自定义模板 (7个端点)
# ================================================================
echo -e "${CYAN}━━━ 7. 自定义模板 API (7 tests) ━━━${NC}"

# 7.1 获取自定义模板列表(空)
run_test 46 "自模板" "GET /api/custom-templates - 空列表" \
  "GET" "$BASE/api/custom-templates" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "templates"'

# 7.2 创建自定义模板
CREATE_TPL_RESP=$(curl -s --max-time 10 -X POST -H "Content-Type: application/json" \
  -d '{"name":"我的演唱会模板","description":"定制版演唱会协议","icon":"fa-music","color":"purple","industry":"演唱会","defaultParams":{"investmentAmount":"1000万元"}}' \
  "$BASE/api/custom-templates")
CUSTOM_TPL_ID=$(echo "$CREATE_TPL_RESP" | grep -o '"templateId":"[^"]*"' | cut -d'"' -f4)

if [ -n "$CUSTOM_TPL_ID" ] && echo "$CREATE_TPL_RESP" | grep -q '"success":true'; then
  PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1))
  printf "${GREEN}  [47] PASS${NC} [自模板] POST /api/custom-templates - 创建 → id=$CUSTOM_TPL_ID\n"
  RESULTS="${RESULTS}\n| 47 | 自模板 | 创建自定义模板 | POST | PASS | id=${CUSTOM_TPL_ID} |"
else
  FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1))
  printf "${RED}  [47] FAIL${NC} [自模板] POST /api/custom-templates - 创建失败\n"
  RESULTS="${RESULTS}\n| 47 | 自模板 | 创建自定义模板 | POST | FAIL | 无ID |"
fi

# 7.3 获取单个自定义模板
run_test 48 "自模板" "GET /api/custom-templates/:id - 获取单个" \
  "GET" "$BASE/api/custom-templates/$CUSTOM_TPL_ID" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "template"'

# 7.4 获取不存在的自定义模板 → 404
run_test 49 "自模板" "GET /api/custom-templates/:id - 不存在404" \
  "GET" "$BASE/api/custom-templates/nonexistent_id" "" \
  '[ "$http_code" = "404" ]'

# 7.5 更新自定义模板
run_test 50 "自模板" "PUT /api/custom-templates/:id - 更新" \
  "PUT" "$BASE/api/custom-templates/$CUSTOM_TPL_ID" \
  '{"name":"更新后的模板","description":"更新描述"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已更新"'

# 7.6 复制系统模板
run_test 51 "自模板" "POST clone/:sourceId - 复制系统模板" \
  "POST" "$BASE/api/custom-templates/clone/concert" \
  '{"name":"演唱会模板副本"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已复制"'

# 7.7 从项目创建模板
run_test 52 "自模板" "POST from-project - 从项目创建" \
  "POST" "$BASE/api/custom-templates/from-project" \
  '{"name":"项目衍生模板","description":"测试","projectParams":{"investmentAmount":"2000万"},"sourceTemplateId":"concert"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已从项目创建"'

# 7.8 从不存在的项目创建 → 404
run_test 53 "自模板" "POST from-project - 源模板不存在404" \
  "POST" "$BASE/api/custom-templates/from-project" \
  '{"name":"x","sourceTemplateId":"nonexistent"}' \
  '[ "$http_code" = "404" ]'

# 7.9 删除自定义模板
run_test 54 "自模板" "DELETE /api/custom-templates/:id - 删除" \
  "DELETE" "$BASE/api/custom-templates/$CUSTOM_TPL_ID" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已删除"'

# 7.10 删除不存在的模板 → 404
run_test 55 "自模板" "DELETE custom-templates/:id - 不存在404" \
  "DELETE" "$BASE/api/custom-templates/nonexistent_id_999" "" \
  '[ "$http_code" = "404" ]'

echo ""

# ================================================================
# 第8组: Agent工作流 (6个端点 - 非LLM部分)
# ================================================================
echo -e "${CYAN}━━━ 8. Agent工作流 API - 基础 (6 tests) ━━━${NC}"

# 8.1 获取Agent列表
run_test 56 "Agent" "GET /api/agents - Agent列表" \
  "GET" "$BASE/api/agents" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "investment-revenue"'

# 8.2 获取单个Agent
run_test 57 "Agent" "GET /api/agents/:id - 获取投资Agent" \
  "GET" "$BASE/api/agents/investment-revenue" "" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "expertise"'

# 8.3 获取不存在的Agent → 404
run_test 58 "Agent" "GET /api/agents/:id - 不存在404" \
  "GET" "$BASE/api/agents/nonexistent-agent" "" \
  '[ "$http_code" = "404" ]'

# 8.4 确认智能修改(无修改)
run_test 59 "Agent" "POST smart-change/confirm - 无修改" \
  "POST" "$BASE/api/agents/smart-change/confirm" \
  '{"projectId":"p1","confirmedPrimaryChanges":[],"confirmedInferredChanges":[],"originalMessage":"test","perspective":"investor"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "没有选中"'

# 8.5 确认智能修改(有修改)
run_test 60 "Agent" "POST smart-change/confirm - 有修改" \
  "POST" "$BASE/api/agents/smart-change/confirm" \
  '{"projectId":"p1","confirmedPrimaryChanges":[{"key":"investmentAmount","paramName":"联营资金","oldValue":"500万","newValue":"800万","changeType":"direct","confidence":"high","reason":"用户要求"}],"confirmedInferredChanges":[{"key":"breachPenalty","paramName":"违约金","oldValue":"100万","newValue":"160万","changeType":"inferred","confidence":"high","reason":"联动调整"}],"originalMessage":"投资金额改成800万","perspective":"borrower"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "成功应用"'

# 8.6 登出(最后执行)
run_test 61 "认证" "POST /api/auth/logout - 登出" \
  "POST" "$BASE/api/auth/logout" '{}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "已登出"' \
  10 "Authorization: Bearer $AUTH_TOKEN"

echo ""

# ================================================================
# 第9组: AI/LLM驱动的API (9个端点 - 需要API Key)
# ================================================================
echo -e "${CYAN}━━━ 9. AI/LLM 驱动 API (9 tests, timeout=60s) ━━━${NC}"

# AI通用请求体
AI_TEMPLATE_ID="concert"
AI_PARAMS='{"investmentAmount":"1800万","revenueShareRatio":"70","annualYieldRate":"33","breachPenalty":"本次联营资金的20%"}'

# 9.1 路由分析
run_test 62 "AI" "POST /api/agents/route - 路由分析" \
  "POST" "$BASE/api/agents/route" \
  '{"message":"把投资金额改成800万"}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "targetAgents\|success"' \
  60

# 9.2 多Agent并行处理
run_test 63 "AI" "POST /api/agents/process - 多Agent处理" \
  "POST" "$BASE/api/agents/process" \
  "{\"message\":\"投资金额改为800万\",\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS,\"perspective\":\"borrower\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "changes\|success"' \
  60

# 9.3 单Agent处理
run_test 64 "AI" "POST /api/agents/:id/process - 单Agent" \
  "POST" "$BASE/api/agents/investment-revenue/process" \
  "{\"message\":\"分成比例降到60%\",\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS,\"perspective\":\"investor\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success"' \
  60

# 9.4 智能条款协商V3
run_test 65 "AI" "POST /api/agents/smart-change - 智能协商V3" \
  "POST" "$BASE/api/agents/smart-change" \
  "{\"message\":\"把违约金降低到15%\",\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS,\"perspective\":\"borrower\",\"enableLegalTransform\":true}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "primaryChanges\|success"' \
  60

# 9.5 法律顾问转化 (moduleChanges需包含agentId/agentName/understood/changes数组)
run_test 66 "AI" "POST /api/agents/legal-transform - 法律转化" \
  "POST" "$BASE/api/agents/legal-transform" \
  "{\"originalInput\":\"把投资金额改成800万\",\"moduleChanges\":[{\"agentId\":\"investment-revenue\",\"agentName\":\"投资分成专家\",\"understood\":\"用户希望将联营资金从1800万调整为800万\",\"changes\":[{\"key\":\"investmentAmount\",\"paramName\":\"联营资金\",\"oldValue\":\"1800万\",\"newValue\":\"800万\",\"clauseText\":\"联营资金由1800万元调整为800万元\"}]}],\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS,\"perspective\":\"borrower\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "legalSummary\|success\|transformedChanges"' \
  60

# 9.6 AI解析变更
run_test 67 "AI" "POST /api/parse-change - 解析变更" \
  "POST" "$BASE/api/parse-change" \
  "{\"message\":\"投资金额改为600万\",\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "understood\|changes"' \
  60

# 9.7 谈判建议
run_test 68 "AI" "POST /api/ai/negotiate-advice - 谈判建议" \
  "POST" "$BASE/api/ai/negotiate-advice" \
  "{\"currentParams\":$AI_PARAMS,\"negotiationHistory\":[],\"perspective\":\"investor\",\"templateName\":\"演唱会联营协议\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success\|suggestions\|analysis"' \
  60

# 9.8 风险评估
run_test 69 "AI" "POST /api/ai/risk-assessment - 风险评估" \
  "POST" "$BASE/api/ai/risk-assessment" \
  "{\"currentParams\":$AI_PARAMS,\"templateName\":\"演唱会联营协议\",\"negotiationHistory\":[]}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success\|riskBreakdown\|overallRisk"' \
  60

# 9.9 市场对标
run_test 70 "AI" "POST /api/ai/market-benchmark - 市场对标" \
  "POST" "$BASE/api/ai/market-benchmark" \
  "{\"currentParams\":$AI_PARAMS,\"templateName\":\"演唱会联营协议\",\"industry\":\"演唱会/娱乐\"}" \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "success\|benchmarks\|marketAnalysis"' \
  60

# 9.10 AI助手聊天
run_test 71 "AI" "POST /api/ai/chat - AI助手聊天" \
  "POST" "$BASE/api/ai/chat" \
  '{"messages":[{"role":"user","content":"你好，请介绍一下这个平台"}]}' \
  '[ "$http_code" = "200" ] && echo "$body" | grep -q "message"' \
  60

# 9.11 智能条款流式(验证SSE连接)
echo -n "  "
TOTAL=$((TOTAL + 1))
SSE_RESP=$(curl -s --max-time 60 -N -H "Content-Type: application/json" \
  -d "{\"message\":\"把分成比例改到65%\",\"templateId\":\"$AI_TEMPLATE_ID\",\"currentParams\":$AI_PARAMS,\"perspective\":\"borrower\"}" \
  "$BASE/api/agents/smart-change-stream" 2>/dev/null | head -c 2000)

if echo "$SSE_RESP" | grep -q "event:"; then
  PASS=$((PASS + 1))
  printf "${GREEN}  [72] PASS${NC} [AI] POST smart-change-stream - SSE流式\n"
  RESULTS="${RESULTS}\n| 72 | AI | SSE流式智能协商 | POST | PASS | 收到SSE事件 |"
else
  FAIL=$((FAIL + 1))
  printf "${RED}  [72] FAIL${NC} [AI] POST smart-change-stream - SSE流式 → 无事件\n"
  RESULTS="${RESULTS}\n| 72 | AI | SSE流式智能协商 | POST | FAIL | 无SSE事件 |"
fi

echo ""

# ================================================================
# 总结
# ================================================================
END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo "================================================================"
echo -e "  ${CYAN}全覆盖 API 测试报告${NC}"
echo "================================================================"
echo ""
echo -e "  总计测试: ${TOTAL}"
echo -e "  ${GREEN}通过: ${PASS}${NC}"
echo -e "  ${RED}失败: ${FAIL}${NC}"
echo -e "  ${YELLOW}跳过: ${SKIP}${NC}"
echo ""

if [ $TOTAL -gt 0 ]; then
  RATE=$((PASS * 100 / TOTAL))
  echo -e "  通过率: ${RATE}%"
else
  echo -e "  通过率: N/A"
fi

echo -e "  总耗时: ${DURATION}s"
echo ""
echo "================================================================"
echo ""

# 详细表格
echo "| # | 分组 | 测试名称 | 方法 | 结果 | 详情 |"
echo "|---|------|----------|------|------|------|"
echo -e "$RESULTS"
echo ""

# 返回失败数作为退出码
exit $FAIL
