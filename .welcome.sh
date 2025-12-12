# -----------------------------------------------------------------------------
#  FINAL DASHBOARD (Merged GPU+VRAM, Clean CPU, Custom Weather Labels)
# -----------------------------------------------------------------------------

# --- CONFIGURATION ---
OFFSET=6          # Global Left Margin
COL_START=55      # Right Column Start Position
LEFT_COL="/tmp/terminal_left"
RIGHT_COL="/tmp/terminal_right"
WEATHER_CACHE="$HOME/.weather_cache"

# --- 1. WEATHER CACHE LOGIC ---
NOW=$(date +%s)
if [ -f "$WEATHER_CACHE" ]; then
    LAST_UPDATE=$(stat -c %Y "$WEATHER_CACHE")
    DIFF=$((NOW - LAST_UPDATE))
else
    DIFF=99999
fi

if [ $DIFF -gt 1800 ]; then
    # We fetch ONLY icon+temp (%c %t) and manually print labels to avoid '+' signs
    NEW_WEATHER=$(
        # Helsinki (Blue FI)
        w=$(curl -s --max-time 2 "wttr.in/Helsinki?format=%c+%t")
        echo "  $(tput setaf 4)[FI]$(tput sgr0) Helsinki:   $w"
        
        # Darmstadt (Yellow DE)
        w=$(curl -s --max-time 2 "wttr.in/Darmstadt?format=%c+%t")
        echo "  $(tput setaf 3)[DE]$(tput sgr0) Darmstadt:  $w"

        # HCMC (Red VN) - Manually labeled
        w=$(curl -s --max-time 2 "wttr.in/Ho+Chi+Minh+City?format=%c+%t")
        echo "  $(tput setaf 1)[VN]$(tput sgr0) HCMC:       $w"
    )
    
    # Save only if valid
    if echo "$NEW_WEATHER" | grep -q ":"; then
        echo "$NEW_WEATHER" > "$WEATHER_CACHE"
    elif [ ! -f "$WEATHER_CACHE" ]; then
        echo "  (Offline)" > "$WEATHER_CACHE"
    fi
fi

# --- 2. LEFT COLUMN (Pokemon) ---
{
    echo ""
    tput setaf 6; tput bold
    fortune -s | cowsay -f ~/.ghost.cow
    tput sgr0
    pokemon-colorscripts --random --no-title
    echo ""
} | sed "s/^/$(printf '%*s' $OFFSET '')/" > "$LEFT_COL"

# --- 3. RIGHT COLUMN (Stats) ---
{
    echo "" 
    
    # SYSTEM
    tput setaf 3; tput bold; echo " 🐧 SYSTEM"; tput sgr0
    echo " ---------------------"
    distro=$(grep "PRETTY_NAME" /etc/os-release | cut -d'"' -f2)
    echo "  Distro:  ${distro:-Linux}"
    echo "  Kernel:  $(uname -r | cut -d'-' -f1)"
    echo "  Uptime:  $(uptime -p | sed 's/up //')"
    echo ""

    # HARDWARE
    tput setaf 3; tput bold; echo " 💻 HARDWARE"; tput sgr0
    echo " ---------------------"
    
    # CPU: Aggressive cleanup to remove "16- Processor" artifacts
    cpu_model=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)
    # Remove 'Processor', 'Core', 'Compute Engine', and trailing hyphens/numbers
    cpu_short=$(echo "$cpu_model" | sed 's/(R)//g; s/(TM)//g; s/Processor//g; s/[0-9]*-Core//g; s/Core//g; s/Intel//g; s/AMD//g; s/- $//g' | xargs)
    echo "  CPU:     $cpu_short"
    echo "  Cores:   $(nproc) Cores"
    
    # GPU & VRAM (Merged Line)
    if command -v nvidia-smi &> /dev/null; then
        # NVIDIA Best Method
        gpu_name=$(nvidia-smi --query-gpu=name --format=csv,noheader | head -n 1)
        gpu_mem=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader | head -n 1)
        # Combine them: "RTX 4090 (24576 MiB)"
        echo "  GPU:     $gpu_name ($gpu_mem)"
    else
        # Fallback Method
        gpu_name=$(lspci 2>/dev/null | grep -E 'VGA|3D' | grep -oP '(?<=\[).+(?=\])' | head -n 1)
        if [ -z "$gpu_name" ]; then
             gpu_name=$(lspci 2>/dev/null | grep -E 'VGA|3D' | head -n 1 | cut -d':' -f3 | sed 's/.*Controller//;s/.*Corporation//;s/(rev.*)//' | xargs)
        fi
        
        # VRAM fallback
        if command -v glxinfo &> /dev/null; then
             vram_val=$(glxinfo | grep -i "video memory" | head -n 1 | cut -d: -f2 | xargs)
             [ -z "$vram_val" ] && vram_val="N/A"
        else
             vram_val=""
        fi
        
        # Print combined
        if [ -n "$vram_val" ]; then
            echo "  GPU:     $gpu_name ($vram_val)"
        else
            echo "  GPU:     $gpu_name"
        fi
    fi
    
    # RAM
    ram_usage=$(free -h | awk '/^Mem/ {print $3 "/" $2}')
    echo "  RAM:     $ram_usage"
    echo ""

    # WEATHER
    tput setaf 3; tput bold; echo " 🌍 GLOBAL WEATHER"; tput sgr0
    echo " ---------------------"
    cat "$WEATHER_CACHE" 2>/dev/null || echo "  Loading..."
    
} > "$RIGHT_COL"

# --- 4. RENDER ---
cat "$LEFT_COL"
lines=$(wc -l < "$LEFT_COL")
tput cuu "$lines"

while IFS= read -r line; do
    tput cr
    tput cuf $COL_START
    echo "$line"
done < "$RIGHT_COL"

right_lines=$(wc -l < "$RIGHT_COL")
remaining_lines=$((lines - right_lines))
if [ "$remaining_lines" -gt 0 ]; then
    tput cud "$remaining_lines"
fi
echo ""