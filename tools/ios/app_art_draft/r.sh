cd /home/claude/cross-county-courier-z
XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2048x2048x24" /home/claude/godot/godot --path . --rendering-driver opengl3 --resolution ${2:-700x700} res://tools/ios/app_art.tscn -- --shots=$1 --out=/tmp/art 2>&1 | grep -E "SHOT|SCRIPT|ERROR.*(gd|Parse)|at: .*gd|error" 
