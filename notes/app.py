import os
from uuid import uuid4

import redis
from flask import Flask, jsonify, redirect, render_template_string, request

app = Flask(__name__)
app.json.ensure_ascii = False
db = redis.Redis(host=os.environ["REDIS_HOST"], port=int(os.environ["REDIS_PORT"]),
                 decode_responses=True, socket_connect_timeout=2, socket_timeout=2)


@app.errorhandler(redis.RedisError)
def unavailable(error):
    app.logger.error("Redis unavailable: %s", error)
    return jsonify(error="Redis unavailable"), 503


@app.get("/health")
def health():
    return jsonify(ready=db.ping())


@app.get("/")
def home():
    return render_template_string("""
    <!doctype html><html lang="ru"><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Мои заметки</title>
    <style>
    body{max-width:640px;margin:9vh auto;padding:20px;background:#f4f3ed;color:#153a34;font:18px system-ui}
    small,a{color:#24665b}form{display:flex;gap:8px;margin:32px 0}
    input,button,article{font:inherit;padding:14px;border:1px solid #cbd6cc;border-radius:10px}
    input{flex:1;min-width:0}button{background:#15584c;color:white;cursor:pointer}
    article{background:white;margin:12px 0;overflow-wrap:anywhere}code{font-size:12px;color:#627971}
    </style>
    <small>FLASK + REDIS · Просмотров {{ hits }}</small><h1>Мои заметки</h1>
    <form method="post" action="/notes"><input name="text" required maxlength="300"
    placeholder="Текст заметки"><button>Добавить</button></form>
    {% for note in notes %}<article>{{ note.text }}<br><code>{{ note.id }}</code></article>
    {% else %}<p>Здесь появится первая заметка.</p>{% endfor %}
    <a href="/notes">Открыть JSON</a></html>
    """, hits=db.incr("hits"), notes=read_notes())


def read_notes():
    return [{"id": key, "text": value} for key, value in db.hgetall("notes").items()]


@app.get("/notes")
def notes():
    return jsonify(read_notes())


@app.post("/notes")
def create():
    data = request.get_json(silent=True) if request.is_json else request.form
    text = data.get("text") if isinstance(data, dict) else None
    if not isinstance(text, str) or not 1 <= len(text.strip()) <= 300:
        return jsonify(error="Expected 1 to 300 characters"), 400
    key = uuid4().hex
    db.hset("notes", key, text.strip())
    if request.is_json:
        return jsonify(id=key, text=text.strip()), 201
    return redirect("/", code=303)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
