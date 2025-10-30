#!/bin/bash
# Build software components

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo "========================================"
echo "  Heart Monitor - Software Build"
echo "========================================"
echo ""

# Build C driver
echo -e "${YELLOW}Building C driver...${NC}"
cd ../sw/c_driver

if command -v aarch64-linux-gnu-gcc &> /dev/null; then
    echo "Using cross-compiler: aarch64-linux-gnu-gcc"
    make clean
    make
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ C driver built successfully${NC}"
        ls -lh heart_monitor_test libheartmonitor.a
    else
        echo -e "${RED}✗ C driver build failed${NC}"
        exit 1
    fi
else
    echo -e "${YELLOW}Warning: Cross-compiler not found${NC}"
    echo "Install with:"
    echo "  Arch: sudo pacman -S aarch64-linux-gnu-gcc"
    echo "  Ubuntu: sudo apt install gcc-aarch64-linux-gnu"
    echo ""
    echo "Or build natively on the Zynq board with: make CC=gcc"
fi

cd ../../scripts

echo ""
echo -e "${YELLOW}Checking Python dependencies...${NC}"
cd ../sw/python_api

if command -v python3 &> /dev/null; then
    if python3 -c "import requests" 2>/dev/null; then
        echo -e "${GREEN}✓ Python dependencies OK${NC}"
    else
        echo -e "${YELLOW}Installing Python dependencies...${NC}"
        pip install -r requirements.txt
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓ Python dependencies installed${NC}"
        else
            echo -e "${RED}✗ Failed to install Python dependencies${NC}"
        fi
    fi
    
    # Make scripts executable
    chmod +x heart_api_client.py test_api_server.py
    echo -e "${GREEN}✓ Python scripts ready${NC}"
else
    echo -e "${RED}✗ Python3 not found${NC}"
fi

cd ../../scripts

echo ""
echo "========================================"
echo -e "${GREEN}Software build complete!${NC}"
echo "========================================"
echo ""
echo "Next steps:"
echo "1. Transfer files to Zynq board:"
echo "   scp ../sw/c_driver/heart_monitor_test root@<board-ip>:/root/"
echo "   scp ../sw/python_api/*.py root@<board-ip>:/root/"
echo ""
echo "2. Run on board:"
echo "   ./heart_monitor_test"
echo "   python3 heart_api_client.py --api-url http://your-server/api"
echo ""

