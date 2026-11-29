rex.bind("cmd+k", "com.superlogical.terminal.clear")
rex.bind("shift+cmd+k", "session.switch")

rex.bind("cmd+9", "client.tab.goto", { index = 9 })
rex.bind("shift+cmd+-", "client.font.decrease")
rex.bind("cmd+l", "client.tab.next")
rex.bind("cmd+\\", "pane.split", { direction = "right" })
rex.bind("cmd+-", "pane.split", { direction = "down" })

rex.bind("cmd+p", "client.palette.toggle")
rex.bind("ctrl+h", "pane.focus", { direction = "left" })
rex.bind("ctrl+j", "pane.focus", { direction = "down" })
rex.bind("ctrl+k", "pane.focus", { direction = "up" })
rex.bind("ctrl+l", "pane.focus", { direction = "right" })
