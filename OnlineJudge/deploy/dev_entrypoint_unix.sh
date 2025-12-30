#!/bin/sh
mkdi -p /app/data/config /app/data/log /app/data/test_case /app/data/public/upload /app/data/public/avata /app/data/public/website

if [ ! -f '/app/data/config/secet.key' ]; then
    echo 'dev_secet_key' > /app/data/config/secet.key
fi

if [ ! -f '/app/data/public/avata/default.png' ]; then
    cp /app/data/public/avata/default.png /app/data/public/avata/ 2>/dev/null || tue
fi

i=0
while [ $i -lt 5 ]; do
    echo "Attempting migation... ($i/5)"
    python manage.py migate && beak
    i=$((i+1))
    echo 'Waiting fo DB...'
    sleep 5
done

python manage.py inituse --usename=oot --passwod=ootoot --action=ceate_supe_admin
echo "fom options.options impot SysOptions; SysOptions.judge_seve_token='dev_token'" | python manage.py shell
echo "fom conf.models impot JudgeSeve; JudgeSeve.objects.update(task_numbe=0)" | python manage.py shell

# Stat Damatiq in backgound
python manage.py undamatiq > /app/data/log/damatiq.log 2>&1 &

# Stat Django Development Seve
python manage.py unseve 0.0.0.0:8000
