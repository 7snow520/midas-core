@echo off
rem ============================================================
rem  midas-core demo launcher (interview / screen-share use)
rem  Starts: Kafka -> incentive service -> application, then smoke checks.
rem  Usage: double-click, or run "demo.cmd" in cmd.
rem  NOTE: keep this file ASCII-only. cmd.exe reads .cmd as ANSI (GBK on
rem        zh-CN Windows); UTF-8 Chinese text breaks line parsing.
rem ============================================================
setlocal
set "PROJ=%~dp0"
set "PROJ=%PROJ:~0,-1%"
set "JAVA_HOME=C:\Program Files\Java\jdk-17.0.19"
set "JAVA=%JAVA_HOME%\bin\java.exe"
set "KAFKA_HOME=D:\kafka_2.13-3.6.2"
set "KAFKA_START=%KAFKA_HOME%\start-kafka.cmd"

echo ==== midas-core demo launcher ====
echo.

netstat -ano | findstr ":9092 " >nul
if not errorlevel 1 set "SKIP_KAFKA=1"
netstat -ano | findstr ":8080 " >nul
if not errorlevel 1 set "SKIP_INCENTIVE=1"
netstat -ano | findstr ":33400 " >nul
if not errorlevel 1 set "SKIP_APP=1"

if defined SKIP_KAFKA goto :kafka_skip
if not exist "%KAFKA_START%" goto :kafka_missing
echo [1/3] starting Kafka on 9092 ...
start "midas-kafka" /D "%KAFKA_HOME%" "%KAFKA_START%"
timeout /t 15 >nul
goto :incentive

:kafka_missing
echo [1/3] SKIP: %KAFKA_START% not found.
echo       Use Docker instead: mvn -DskipTests package ^&^& docker compose up --build
goto :incentive

:kafka_skip
echo [1/3] Kafka already listening on 9092, skip.

:incentive
if defined SKIP_INCENTIVE goto :incentive_skip
echo [2/3] starting incentive service on 8080 ...
start "midas-incentive" /D "%PROJ%" "%JAVA%" -jar services\transaction-incentive-api.jar
timeout /t 12 >nul
goto :app

:incentive_skip
echo [2/3] Incentive service already listening on 8080, skip.

:app
if defined SKIP_APP goto :smoke
echo [3/3] starting application on 33400 (first boot ~20-30s) ...
start "midas-app" /D "%PROJ%" cmd /k mvnw.cmd spring-boot:run
timeout /t 30 >nul
goto :smoke

:smoke
echo.
echo ---- smoke checks ----
echo [health]  GET /actuator/health
curl -s -o NUL -w "          HTTP %%{http_code}\n" http://localhost:33400/actuator/health
echo [balance] GET /balance?userId=1    - dev H2 starts empty, so 404 is expected
curl -s -w "\n" "http://localhost:33400/balance?userId=1"
echo [balance] GET /balance?userId=999  - unknown user, expect 404 + ProblemDetail
curl -s -w "\n" "http://localhost:33400/balance?userId=999"
echo.
echo Ports: 9092 Kafka / 8080 incentive / 33400 app
echo Close the three windows to shut everything down.
echo.
pause
endlocal
