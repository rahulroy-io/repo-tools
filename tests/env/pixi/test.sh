set -e
original=$PATH
source env/pixi/activate-pixi.sh --version v0.87.0
[ "$(pixi --version)" = 'pixi 0.87.0' ]
active=$PATH
curl() { return 1; }
source env/pixi/activate-pixi.sh
[ "$PATH" = "$active" ]
if source env/pixi/activate-pixi.sh 0.0.1; then exit 1; fi
[ "$PATH" = "$active" ]
deactivate-pixi
[ "$PATH" = "$original" ]
