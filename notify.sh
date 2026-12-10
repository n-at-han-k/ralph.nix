#!/usr/bin/env bash

if [ $# -eq 0 ]; then
  message="Ralph build finished"
else
  message="$*"
fi

if paplay "@SOUND_THEME@/share/sounds/freedesktop/stereo/complete.oga"; then
  :
fi

espeak-ng "$message"
