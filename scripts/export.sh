#!/bin/bash
EXPECTED_ARGS=3
if [[ $# -ne $EXPECTED_ARGS ]]; then
  echo "Expected format: ./export.sh dst src dst_name"
  exit 1
fi
dst_dir="$1"
src_dir="$2"
dst_name="$3"
num=0
for dir in $(ls --directory $(readlink -m "$src_dir")/*/)
do
  echo "$num: $dir"
  num=$((num+1))
done

# TODO: Need to change to cases where >= 10 dirs
read -n1 -p "Which dir: " id
echo ""
echo ""
num=0
for dir in $(ls --directory $(readlink -m "$src_dir")/*/)
do
  suffix=$(echo "$dir" | awk -F '/' '{print $(NF-1)}')
  if [[ "$num" == "$id" ]]; then
    mkdir -p $(readlink -m "$dst_dir/$dst_name")
    ls "$dir"
    for file in $(ls "$dir")
    do
      file=$(echo "$file" | awk -F '.' '{print $1}')
      if [[ "$file" == "SaveGameInfo" ]]; then
        echo $(readlink -m "$file")
        xmllint --noblanks --output $(readlink -m "$dst_dir/$dst_name/$file") $(readlink -m "$dir/$file.xml")
      else
        echo $(readlink -m "$dst_name")
        xmllint --noblanks --output $(readlink -m "$dst_dir/$dst_name/$dst_name") $(readlink -m "$dir/$file.xml")
      fi
    done
    exit 0
  fi
  num=$((num+1))
done

echo "key not found!"
exit 1
