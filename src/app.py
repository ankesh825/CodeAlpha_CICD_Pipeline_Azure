from collections import deque
from datetime import datetime, timezone
import os
import socket
import time
import psutil
from flask import Flask, g, jsonify, render_template, request

app = Flask(__name__)
app.config['TEMPLATES_AUTO_RELOAD'] = True

start_time = time.time()
started_at = datetime.now(timezone.utc).isoformat()
process = psutil.Process(os.getpid())
psutil.cpu_percent(interval=None)

recent_requests = deque()
recent_latencies_ms = deque(maxlen=50)
total_requests = 0


@app.before_request
def before_request():
    g.req_start = time.perf_counter()


@app.after_request
def after_request(response):
    global total_requests
    if request.path in ('/', '/health', '/api/info', '/api/metrics'):
        now = time.time()
        total_requests += 1
        recent_requests.append(now)
        cutoff = now - 60
        while recent_requests and recent_requests[0] < cutoff:
            recent_requests.popleft()
        if hasattr(g, 'req_start'):
            elapsed_ms = (time.perf_counter() - g.req_start) * 1000
            recent_latencies_ms.append(elapsed_ms)

    if request.path == '/health' or request.path.startswith('/api/'):
        response.headers['Access-Control-Allow-Origin'] = '*'
        response.headers['Access-Control-Allow-Methods'] = 'GET, OPTIONS'
        response.headers['Access-Control-Allow-Headers'] = 'Content-Type'
    return response


@app.route('/')
def index():
    return render_template(
        'index.html',
        build_id=os.environ.get('BUILD_ID', 'local')
    )


@app.route('/health')
def health():
    uptime = time.time() - start_time
    return jsonify({
        'status': 'healthy',
        'uptime_seconds': round(uptime, 2),
        'started_at': started_at,
        'version': os.environ.get('APP_VERSION', '1.0.0'),
        'environment': os.environ.get('APP_ENV', 'development'),
        'build_id': os.environ.get('BUILD_ID', 'local')
    })


@app.route('/api/info')
def info():
    registry_url = os.environ.get('DOCKER_REGISTRY_SERVER_URL', '')
    registry = registry_url.replace('https://', '').replace('http://', '').strip('/')
    website_host = os.environ.get('WEBSITE_HOSTNAME', '')
    azure_configured = bool(website_host or os.environ.get('APP_ENV') == 'production')

    return jsonify({
        'app': 'CodeAlpha Azure CI/CD Demo App',
        'version': os.environ.get('APP_VERSION', '1.0.0'),
        'build_id': os.environ.get('BUILD_ID', 'local'),
        'environment': os.environ.get('APP_ENV', 'development'),
        'container': os.environ.get('CONTAINER_NAME', socket.gethostname()),
        'hostname': socket.gethostname(),
        'region': os.environ.get('REGION', 'local'),
        'registry': registry or 'Not configured (local)',
        'app_service': website_host or f'localhost:{os.environ.get("PORT", "5000")}',
        'azure_configured': azure_configured,
        'started_at': started_at
    })


@app.route('/api/metrics')
def metrics():
    now = time.time()
    cutoff = now - 60
    while recent_requests and recent_requests[0] < cutoff:
        recent_requests.popleft()

    avg_ms = (
        round(sum(recent_latencies_ms) / len(recent_latencies_ms), 2)
        if recent_latencies_ms else 0.0
    )
    mem_info = process.memory_info()

    return jsonify({
        'avg_response_ms': avg_ms,
        'cpu_percent': round(psutil.cpu_percent(interval=None), 1),
        'memory_percent': round(psutil.virtual_memory().percent, 1),
        'process_memory_mb': round(mem_info.rss / (1024 * 1024), 1),
        'requests_per_min': len(recent_requests),
        'total_requests': total_requests,
        'uptime_seconds': round(now - start_time, 2)
    })


@app.errorhandler(404)
def not_found(error):
    if request.path.startswith('/api/'):
        return jsonify({'error': 'Endpoint not found', 'path': request.path}), 404
    return 'Page not found', 404


@app.errorhandler(500)
def server_error(error):
    if request.path.startswith('/api/'):
        return jsonify({'error': 'Internal server error'}), 500
    return 'Internal server error', 500


if __name__ == '__main__':
    app.run(host='0.0.0.0', port=int(os.environ.get('PORT', 5000)))
