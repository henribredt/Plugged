#!/bin/sh
set -eu
cd "$(dirname "$0")"
eval "$(sed -n '/^power()/,/^restore()/p' helper.sh | sed '$d')"
[ "$(power "Now drawing from 'AC Power'")" = AC ]
[ "$(power "Now drawing from 'Battery Power'")" = battery ]
[ "$(power '')" = battery ]
[ "$(decision 1 AC No 0)" = acquire ]
[ "$(decision 1 AC Yes 1)" = active ]
[ "$(decision 1 AC Yes 0)" = external ]
[ "$(decision 1 battery Yes 1)" = release ]
[ "$(decision 1 battery Yes 0)" = idle ]
[ "$(decision 0 AC Yes 1)" = release ]
[ "$(decision 0 AC No 0)" = idle ]
[ "$(decision 1 AC '' 0)" = unknown ]
echo '11 power checks passed'
