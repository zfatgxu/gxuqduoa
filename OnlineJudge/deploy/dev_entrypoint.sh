#!/bin/sh
mkdir -p /app/data/config /app/data/log /app/data/test_case /app/data/public/upload /app/data/public/avatar /app/data/public/website

if [ ! -f '/app/data/config/secret.key' ]; then
    echo 'dev_secret_key' > /app/data/config/secret.key
fi

if [ ! -f '/app/data/public/avatar/default.png' ]; then
    cp /app/data/public/avatar/default.png /app/data/public/avatar/ 2>/dev/null || true
fi

i=0
while [ $i -lt 5 ]; do
    echo "Attempting migration... ($i/5)"
    python manage.py migrate && break
    i=$((i+1))
    echo 'Waiting for DB...'
    sleep 5
done

python manage.py inituser --username=root --password=rootroot --action=create_super_admin
echo "from options.options import SysOptions; SysOptions.judge_server_token='dev_token'" | python manage.py shell
echo "from conf.models import JudgeServer; JudgeServer.objects.update(task_number=0)" | python manage.py shell

# Start Dramatiq in background
python manage.py rundramatiq > /app/data/log/dramatiq.log 2>&1 &

# Start Django Development Server
python manage.py runserver 0.0.0.0:8000
