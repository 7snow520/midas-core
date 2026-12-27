@echo off
chcp 65001 >nul
rem ============================================================
rem  midas-core 一键演示启动器（面试现场用）
rem  依次拉起：Kafka - 激励服务 - 应用，最后做两个冒烟检查
rem  用法：双击本文件，或在 cmd 里执行 demo.cmd
rem  注意：本文件是 UTF-8（无 BOM），第 2 行 chcp 65001 之后才允许出现中文；
rem        加 BOM 或把中文写在 chcp 之前，cmd 都会解析错行。
rem        设置 DEMO_NOPAUSE=1 可跳过结尾的暂停（便于自动化）。
rem ============================================================
setlocal
set "PROJ=%~dp0"
set "PROJ=%PROJ:~0,-1%"
rem JAVA_HOME：优先用现有环境变量，未设置时才退回默认路径；找不到就直接报错退出
if not defined JAVA_HOME set "JAVA_HOME=C:\Program Files\Java\jdk-17.0.19"
set "JAVA=%JAVA_HOME%\bin\java.exe"
if not exist "%JAVA%" (
    echo [错误] 未找到 java.exe：%JAVA%
    echo        请先把 JAVA_HOME 指向 JDK 17 安装目录，再运行本脚本。
    if not defined DEMO_NOPAUSE pause
    exit /b 1
)
rem KAFKA_HOME：同上，未设置时退回默认路径；目录不存在时后面走 :kafka_missing 提示
if not defined KAFKA_HOME set "KAFKA_HOME=D:\kafka_2.13-3.6.2"
set "KAFKA_START=%KAFKA_HOME%\start-kafka.cmd"

echo ==== midas-core 演示启动器 ====
echo.

netstat -ano | findstr ":9092 " >nul
if not errorlevel 1 set "SKIP_KAFKA=1"
netstat -ano | findstr ":8080 " >nul
if not errorlevel 1 set "SKIP_INCENTIVE=1"
netstat -ano | findstr ":33400 " >nul
if not errorlevel 1 set "SKIP_APP=1"

if defined SKIP_KAFKA goto :kafka_skip
if not exist "%KAFKA_START%" goto :kafka_missing
echo [1/3] 启动 Kafka（9092）...
start "midas-kafka" /D "%KAFKA_HOME%" "%KAFKA_START%"
timeout /t 15 >nul
goto :incentive

:kafka_missing
echo [1/3] 跳过：找不到 %KAFKA_START%
echo       没有本地 Kafka 时请改用 Docker：docker compose up --build
goto :incentive

:kafka_skip
echo [1/3] 9092 已在监听，Kafka 跳过。

:incentive
if defined SKIP_INCENTIVE goto :incentive_skip
echo [2/3] 启动激励服务（8080）...
start "midas-incentive" /D "%PROJ%" "%JAVA%" -jar services\transaction-incentive-api.jar
timeout /t 12 >nul
goto :app

:incentive_skip
echo [2/3] 8080 已在监听，激励服务跳过。

:app
if defined SKIP_APP goto :app_skip
echo [3/3] 启动应用（33400），首次启动约 20~30 秒...
start "midas-app" /D "%PROJ%" cmd /k mvnw.cmd spring-boot:run
timeout /t 30 >nul
goto :smoke

:app_skip
echo [3/3] 33400 已在监听，应用跳过。
goto :smoke

:smoke
echo.
echo ---- 冒烟检查 ----
echo [健康检查] GET /actuator/health          预期 200 + status UP
curl -s -o NUL -w "            HTTP %%{http_code}\n" http://localhost:33400/actuator/health
echo [查余额]   GET /balance?userId=1         dev 内存库刚启动无数据，预期 404
curl -s -w "\n" "http://localhost:33400/balance?userId=1"
echo [查余额]   GET /balance?userId=999       不存在用户，预期 404 + ProblemDetail
curl -s -w "\n" "http://localhost:33400/balance?userId=999"
echo.
echo 端口速查：9092 Kafka / 8080 激励服务 / 33400 应用
echo 完整数据流验证：向 topic transactions 发一条 JSON 交易消息后再查 /balance
echo 关闭：直接关掉三个窗口即可
echo.

if defined DEMO_NOPAUSE goto :end
pause
:end
endlocal
