import fs from 'fs';

var ALLOWED_HOSTS = [
    'photos.goonersolutions.com',
    'tv.xls.msk.ru',
    'moq.tv.xls.msk.ru'
];

function load(r, kind) {
    var host = r.variables.ssl_server_name;

    if (ALLOWED_HOSTS.indexOf(host) === -1) {
        ngx.log(ngx.WARN, 'Can\'t load ' + kind + ' for ' + host + ': is not allowed in certs.js');
        return '';
    }

    var cacheKey = host + ':' + kind;
    var dict = ngx.shared.kv;
    var cached = dict.get(cacheKey);
    if (cached) return cached;

    var file = kind === 'cert' ? 'fullchain.pem' : 'privkey.pem';
    var path = '/etc/letsencrypt/live/' + host + '/' + file;

    var data;
    try {
        data = fs.readFileSync(path, 'utf8');
    } catch (e) {
        ngx.log(ngx.WARN, 'Can\'t load ' + kind + ' for ' + host + ': ' + e.message);
        return '';
    }

    dict.set(cacheKey, data);
    return data;
}

function cert(r) { return load(r, 'cert'); }
function key(r) { return load(r, 'key'); }

function clear_cache(r) {
    var dict = ngx.shared.kv;
    ALLOWED_HOSTS.forEach(function (host) {
        dict.delete(host + ':cert');
        dict.delete(host + ':key');
    });
    r.return(200, 'cache cleared\n');
}

export default { cert, key, clear_cache };
