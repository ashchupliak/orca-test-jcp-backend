#!/bin/bash
# Start Chat and Agent AI services for JCP Backend container

set -e

echo "=== Starting AI Services for JCP Backend ==="
echo "Container: ${CONTAINER_NAME:-jcp-backend}"
echo "Starting at: $(date)"

WORKSPACE_DIR="/workspace"
VENV_DIR="/tmp/ai-services-venv"

# Create shared virtual environment for AI services
if [ ! -d "$VENV_DIR" ]; then
    echo "Creating Python virtual environment..."
    python3 -m venv "$VENV_DIR"
fi

# Activate virtual environment
source "$VENV_DIR/bin/activate"

# Install chat service dependencies
if [ ! -d "$WORKSPACE_DIR/ai-services/chat-service" ]; then
    echo "ERROR: Chat service not found at $WORKSPACE_DIR/ai-services/chat-service"
else
    echo "Installing chat service dependencies..."
    cd "$WORKSPACE_DIR/ai-services/chat-service"
    pip install --quiet --no-cache-dir -r requirements.txt || echo "Dependencies already installed"

    echo "Starting chat service on port 8000..."
    nohup "$VENV_DIR/bin/python" app.py > /tmp/chat-service.log 2>&1 &
    CHAT_PID=$!
    echo "Chat service started with PID: $CHAT_PID"

    sleep 2
    if ps -p $CHAT_PID > /dev/null; then
        echo "✓ Chat service is running"
    else
        echo "✗ Chat service failed to start. Check /tmp/chat-service.log"
    fi
fi

# Install agent service dependencies
if [ ! -d "$WORKSPACE_DIR/ai-services/agent-service" ]; then
    echo "ERROR: Agent service not found at $WORKSPACE_DIR/ai-services/agent-service"
else
    echo "Installing agent service dependencies..."
    cd "$WORKSPACE_DIR/ai-services/agent-service"
    pip install --quiet --no-cache-dir -r requirements.txt || echo "Dependencies already installed"

    echo "Starting agent service on port 8001..."
    nohup "$VENV_DIR/bin/python" app.py > /tmp/agent-service.log 2>&1 &
    AGENT_PID=$!
    echo "Agent service started with PID: $AGENT_PID"

    sleep 2
    if ps -p $AGENT_PID > /dev/null; then
        echo "✓ Agent service is running"
    else
        echo "✗ Agent service failed to start. Check /tmp/agent-service.log"
    fi
fi

echo ""
echo "=== AI Services Ready ==="
echo "Chat: http://localhost:8000/health"
echo "Agent: http://localhost:8001/health"
echo ""
