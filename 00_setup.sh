#!/usr/bin/env bash
# Eskandarani BDA - environment setup (Colab, single-node Hadoop + HDFS + PySpark)
# Usage in Colab:  !bash /content/00_setup.sh 2>&1 | tee /content/setup.log
set -e

HADOOP_VER="3.3.6"
TARBALL="/content/hadoop-${HADOOP_VER}.tar.gz"
DRIVE_COPY="/content/drive/MyDrive/hadoop-${HADOOP_VER}.tar.gz"   # optional shared cache on Drive
MIRRORS=(
  "https://dlcdn.apache.org/hadoop/common/hadoop-${HADOOP_VER}/hadoop-${HADOOP_VER}.tar.gz"
  "https://downloads.apache.org/hadoop/common/hadoop-${HADOOP_VER}/hadoop-${HADOOP_VER}.tar.gz"
  "https://mirrors.tuna.tsinghua.edu.cn/apache/hadoop/common/hadoop-${HADOOP_VER}/hadoop-${HADOOP_VER}.tar.gz"
  "https://archive.apache.org/dist/hadoop/common/hadoop-${HADOOP_VER}/hadoop-${HADOOP_VER}.tar.gz"
)

echo "1/5 Installing Java, aria2 and Python packages..."
apt-get -qq update
apt-get -qq install -y openjdk-11-jdk-headless aria2 > /dev/null
pip -q install pyspark==3.5.1 huggingface_hub pyarrow pandas matplotlib seaborn datasets

echo "2/5 Getting Hadoop ${HADOOP_VER}..."
tar_ok() { [ -s "$1" ] && gzip -t "$1" 2>/dev/null; }

if ! tar_ok "$TARBALL"; then
  rm -f "$TARBALL"
  if [ -s "$DRIVE_COPY" ] && tar_ok "$DRIVE_COPY"; then
    echo "   using copy from Google Drive"
    cp "$DRIVE_COPY" "$TARBALL"
  else
    for url in "${MIRRORS[@]}"; do
      echo "   trying: $url"
      rm -f "$TARBALL"
      # abort a mirror that stays below ~1 MB/s, then move to the next one
      aria2c -q -x 16 -s 16 --max-tries=2 --retry-wait=2 --connect-timeout=15 \
             --lowest-speed-limit=1M -d /content -o "hadoop-${HADOOP_VER}.tar.gz" "$url" || true
      if tar_ok "$TARBALL"; then echo "   downloaded OK"; break; fi
    done
  fi
fi

if ! tar_ok "$TARBALL"; then
  echo "ERROR: could not download a valid Hadoop archive from any mirror."
  echo "Download hadoop-${HADOOP_VER}.tar.gz on any fast connection, put it on Google Drive"
  echo "at MyDrive/hadoop-${HADOOP_VER}.tar.gz, mount Drive, and run this script again."
  exit 1
fi

echo "3/5 Extracting Hadoop..."
cd /content
rm -rf /opt/hadoop /content/hadoop-${HADOOP_VER}
tar -xzf "$TARBALL"
mv /content/hadoop-${HADOOP_VER} /opt/hadoop

echo "4/5 Configuring HDFS..."
export JAVA_HOME="/usr/lib/jvm/java-11-openjdk-amd64"
export HADOOP_HOME="/opt/hadoop"
export HADOOP_CONF_DIR="/opt/hadoop/etc/hadoop"
export HDFS_NAMENODE_USER="root"
export HDFS_DATANODE_USER="root"
export HDFS_SECONDARYNAMENODE_USER="root"
export PATH="$PATH:/opt/hadoop/bin:/opt/hadoop/sbin"

cat > "$HADOOP_CONF_DIR/core-site.xml" <<'XML'
<configuration>
  <property><name>fs.defaultFS</name><value>hdfs://localhost:9000</value></property>
</configuration>
XML

cat > "$HADOOP_CONF_DIR/hdfs-site.xml" <<'XML'
<configuration>
  <property><name>dfs.replication</name><value>1</value></property>
  <property><name>dfs.namenode.name.dir</name><value>file:///content/hdfs/nn</value></property>
  <property><name>dfs.datanode.data.dir</name><value>file:///content/hdfs/dn</value></property>
</configuration>
XML

echo "export JAVA_HOME=${JAVA_HOME}" >> "$HADOOP_CONF_DIR/hadoop-env.sh"

echo "5/5 Starting HDFS..."
if pgrep -f "proc_namenode" > /dev/null; then
  echo "   NameNode already running: skipping format (format would erase the data)"
else
  hdfs namenode -format -force > /content/hdfs_format.log 2>&1
  hdfs --daemon start namenode
  hdfs --daemon start datanode
  sleep 15
fi

hdfs dfsadmin -report | head -15
hdfs dfs -mkdir -p /bda/raw/wikipedia /bda/raw/ebooks /bda/clean /bda/alex /bda/mr
hdfs dfs -ls -R /bda
ls /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-*.jar
echo "SETUP DONE"
