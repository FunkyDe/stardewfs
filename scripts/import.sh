#!/bin/bash
dst_dir="$1"
src_dir="$2"
num=0
for dir in $(ls --directory "$src_dir"/*/)
do
  echo "$num: $(readlink -m $dir)"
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
    mkdir -p $(readlink -m "$dst_dir/$suffix")
    for file in $(ls "$dir")
    do
      if [[ ! "$file" =~ _old$ ]]; then
        echo $(readlink -m "$file")
        xmllint --format --output $(readlink -m "$dst_dir/$suffix/$file.xml") $(readlink -m "$dir$file")
      fi
    done
    exit 0
  fi
  num=$((num+1))
done

echo "key not found!"
exit 1
