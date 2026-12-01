# GradeFlow 班级学生成绩管理系统 —— Docker 部署镜像
# 基础镜像固定为 Tomcat 9（JavaEE8 / javax.servlet），不使用 Tomcat 10+。
FROM tomcat:9.0-jdk17-temurin

# 数据目录：H2 文件数据库放在容器卷中，便于持久化
ENV CLASSSCORE_HOME=/data
RUN mkdir -p /data

# 部署 WAR，上下文路径 /classscore
COPY dist/ClassScoreManager.war /usr/local/tomcat/webapps/classscore.war

# 应用启动时会自动建表并写入演示数据
EXPOSE 8080
VOLUME ["/data"]

CMD ["catalina.sh", "run"]