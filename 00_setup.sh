#!/usr/bin/env bash
set -e

echo "1/4 Installing Java & Python packages..."
apt-get -qq update && apt-get -qq install -y openjdk-11-jdk-headless > /dev/null
pip -q install pyspark==3.5.1 huggingface_hub pyarrow pandas matplotlib seaborn

echo "2/4 Downloading & extracting Hadoop..."
cd /content
wget --tries=3 --timeout=30 -q https://archive.apache.org/dist/hadoop/common/hadoop-3.3.6/hadoop-3.3.6.tar.gz
tar -xzf hadoop-3.3.6.tar.gz && rm -rf /opt/hadoop && mv hadoop-3.3.6 /opt/hadoop

echo "3/4 Configuring & formatting HDFS..."
export JAVA_HOME="/usr/lib/jvm/java-11-openjdk-amd64"
export HADOOP_HOME="/opt/hadoop"
export HADOOP_CONF_DIR="/opt/hadoop/etc/hadoop"
export HDFS_NAMENODE_USER="root"
export HDFS_DATANODE_USER="root"
export HDFS_SECONDARYNAMENODE_USER="root"
export PATH="$PATH:/opt/hadoop/bin:/opt/hadoop/sbin"

cat <<'EOF' > "$HADOOP_CONF_DIR/core-site.xml"
<configuration>
  <property>
    <name>fs.defaultFS</name>
    <value>hdfs://localhost:9000</value>
  </property>
</configuration>
EOF

cat <<'EOF' > "$HADOOP_CONF_DIR/hdfs-site.xml"
<configuration>
  <property>
    <name>dfs.replication</name>
    <value>1</value>
  </property>
  <property>
    <name>dfs.namenode.name.dir</name>
    <value>file:///content/hdfs/nn</value>
  </property>
  <property>
    <name>dfs.datanode.data.dir</name>
    <value>file:///content/hdfs/dn</value>
  </property>
</configuration>
EOF

echo "export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64" >> "$HADOOP_CONF_DIR/hadoop-env.sh"

hdfs namenode -format -force > /content/hdfs_format.log 2>&1
hdfs --daemon start namenode
hdfs --daemon start datanode
sleep 15

echo "4/4 Verifying HDFS & creating directories..."
hdfs dfsadmin -report | head -15
hdfs dfs -mkdir -p /bda/raw/wikipedia /bda/raw/ebooks /bda/clean /bda/alex
hdfs dfs -ls -R /bda
ls /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-*.jar
