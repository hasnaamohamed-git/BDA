#!/usr/bin/env bash
set -e

apt-get -qq update
apt-get -qq install -y openjdk-11-jdk-headless > /dev/null
pip -q install pyspark==3.5.1 huggingface_hub pyarrow pandas matplotlib seaborn

cd /content
wget -q https://archive.apache.org/dist/hadoop/common/hadoop-3.3.6/hadoop-3.3.6.tar.gz
tar -xzf hadoop-3.3.6.tar.gz && rm -rf /opt/hadoop && mv hadoop-3.3.6 /opt/hadoop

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

hdfs dfsadmin -report | head -15
hdfs dfs -mkdir -p /bda/raw/wikipedia /bda/raw/ebooks /bda/clean /bda/alex
hdfs dfs -ls -R /bda
ls /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-*.jar
