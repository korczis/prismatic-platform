#!/usr/bin/expect -f

set timeout 60

spawn flyctl postgres attach sparkline-db --app sparkline --database-name sparkline

expect {
    "Would you like to continue?" {
        send "y\r"
        exp_continue
    }
    "Checking for existing attachments" {
        exp_continue
    }
    eof
}

wait
