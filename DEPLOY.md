# DEPLOY.md —— GradeFlow 班级学生成绩管理系统部署手册

本手册面向“没有参与开发的人”，按步骤执行即可从零部署并验证系统。
全部命令均在 **Windows + PowerShell** 下验证通过（Tomcat 9 独立部署方式）。

---

## 一、环境前提

| 组件 | 版本要求 | 本项目实测 |
| --- | --- | --- |
| 操作系统 | Windows 10/11 或 Linux | Windows 11 |
| JDK | 8 / 11 / 17（JavaEE8 兼容） | `D:\java`（OpenJDK 24 运行）、JDK 17 编译 |
| Web 容器 | **Tomcat 9.x**（禁止 Tomcat 10+） | `D:\apache-tomcat-9.0.122-windows-x64\apache-tomcat-9.0.122` |
| 数据库 | 本项目使用 **H2 2.2.224** 文件模式（免安装），如需 MySQL 8 见第六节 | H2 已随 `web/WEB-INF/lib` 提供 |
| 浏览器 | Chrome / Edge 等现代浏览器 | Chrome 126 |

> 技术基线说明：项目使用 **JavaEE8（`javax.servlet.*`）**，未引入 `jakarta.*`，未使用 Tomcat 10+。
> 数据库采用 H2（`MODE=MySQL`，SQL 语法与 MySQL 兼容），是为了让部署环境“零安装”，
> 课程基线中的 MySQL 8 可按下文第六节平滑替换。

---

## 二、获取代码

```powershell
# 方式一：Git
git clone ssh://git@ssh.github.com:443/WJJ822/ClassScoreManager.git
cd ClassScoreManager

# 方式二：直接拷贝项目目录
# 把 ClassScoreManager 整个文件夹复制到本机任意路径，例如 D:\javaproject\ClassScoreManager
```

---

## 三、构建 WAR

项目不依赖 Maven，使用自带的 `build.ps1`：

```powershell
cd D:\javaproject\ClassScoreManager
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

预期输出：

```text
  BUILD SUCCESS
  class : 36
  lib   : 2
  war   : D:\javaproject\ClassScoreManager\dist\ClassScoreManager.war
```

产物：`dist\ClassScoreManager.war`（约 2.9 MB）。

构建脚本会自动选择 JDK：优先 `%JAVA_HOME%`，其次 `C:\Program Files\Microsoft\jdk-17.0.12.7-hotspot`，最后 `D:\java`。

---

## 四、数据库初始化

**无需手动建库建表。** 应用启动时由 `AppContextListener` 调用 `Database.initialize()` 自动完成：

1. 计算数据目录：`-Dclassscore.home` → 环境变量 `CLASSSCORE_HOME` → 项目根目录 `data\`；
2. 创建 H2 文件库 `classscore.mv.db`；
3. 建表：`teacher`、`course`、`student`、`score`、`app_user`；
4. 首次启动写入演示数据：2 个班级、16 名学生、4 门课程、2 次考试、128 条成绩、17 个登录账号。

**重置数据**：停止 Tomcat → 删除 `data` 目录 → 重新启动，系统会重新生成演示数据。

---

## 五、部署与启动（方式 A：Tomcat 9 独立部署，已验证）

### 5.1 一键部署

```powershell
powershell -ExecutionPolicy Bypass -File .\deploy.ps1
```

脚本依次执行：停止旧实例 → 删除旧部署 → 复制 WAR 到 `webapps\classscore.war` → 启动 Tomcat → 轮询首页直到返回 200。

预期输出：

```text
  DEPLOY SUCCESS
  访问地址 : http://localhost:8080/classscore/
```

### 5.2 手动部署（等价步骤）

```powershell
$tomcat = "D:\apache-tomcat-9.0.122-windows-x64\apache-tomcat-9.0.122"
$env:JAVA_HOME = "D:\java"
Copy-Item .\dist\ClassScoreManager.war "$tomcat\webapps\classscore.war" -Force
Start-Process "$tomcat\bin\startup.bat" -WorkingDirectory "$tomcat\bin"
```

### 5.3 停止服务

```powershell
$tomcat = "D:\apache-tomcat-9.0.122-windows-x64\apache-tomcat-9.0.122"
& "$tomcat\bin\shutdown.bat"
```

> 注意：**同一时间只能运行一个实例**。IDEA 的 8081 与独立 Tomcat 的 8080 不能同时启动，
> 因为 H2 是文件数据库，两个进程同时打开会报“数据库正被另一个 Tomcat 占用”。

---

## 六、方式 B：Docker 部署（可选）

```powershell
# 1. 先构建 WAR（同第三节）
powershell -ExecutionPolicy Bypass -File .\build.ps1

# 2. 构建镜像并启动
docker compose up -d --build

# 3. 查看日志
docker compose logs -f classscore
```

镜像基于 `tomcat:9.0-jdk17-temurin`，数据目录挂载到宿主机 `./data-docker`。

**切换到 MySQL 8**（课程基线要求时使用）：

1. 将 `web/WEB-INF/lib/h2-2.2.224.jar` 替换为 `mysql-connector-j-8.x.jar`；
2. 修改 `Database.java` 中的 `jdbcUrl` 为
   `jdbc:mysql://127.0.0.1:3306/classscore?useUnicode=true&characterEncoding=UTF-8&serverTimezone=Asia/Shanghai`；
3. 在 MySQL 中执行 `CREATE DATABASE classscore DEFAULT CHARACTER SET utf8mb4;`；
4. 重新构建、部署。表结构与 SQL 已使用 MySQL 兼容写法（`MERGE` 需改为 `INSERT ... ON DUPLICATE KEY UPDATE`）。

---

## 七、验证访问

1. 浏览器打开 <http://localhost:8080/classscore/>；
2. 教师账号 `teacher / 123456`，学生账号 `20240101 / 123456`；
3. 教师端应能看到“数据总览”，学生端应能看到“我的成绩”；
4. 局域网内其他设备访问：`http://<本机IP>:8080/classscore/`（已实测 `http://172.26.138.84:8080/classscore/login` 返回 200）。

---

## 八、常见问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `Address already in use: bind` / 8080 被占用 | 已有 Tomcat 或 IDEA 实例在运行 | `netstat -ano \| findstr :8080` 找到 PID 后停止，或只保留一个实例 |
| 启动报“数据库正被另一个 Tomcat 占用” | 两个 Tomcat 同时打开同一个 H2 文件 | 停止其中一个；或给两个实例分别指定 `CLASSSCORE_HOME` |
| 访问 404 | WAR 未复制到 `webapps`，或上下文路径不是 `/classscore` | 检查 `webapps\classscore.war`，访问时带上 `/classscore/` |
| 页面 500，日志提示 `ClassNotFoundException: org.h2.Driver` | `WEB-INF/lib` 缺少 H2 驱动 | 确认 `web/WEB-INF/lib/h2-2.2.224.jar` 存在后重新构建 |
| 页面中文乱码 | 容器未按 UTF-8 启动 | 启动参数加 `-Dfile.encoding=UTF-8`（`deploy.ps1` 已设置） |
| 登录后立刻回到登录页 | Cookie 被禁用或 Session 超时 | 检查浏览器 Cookie；`web.xml` 中 session-timeout=30 分钟 |
| Docker 启动后数据丢失 | 未挂载 `/data` 卷 | 确认 `docker-compose.yml` 中 `./data-docker:/data` 生效 |