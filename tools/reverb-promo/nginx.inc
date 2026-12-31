    location = /reverb/alpha-api {
        if ($host != cxyxl.cn) { return 403; }
        access_log off;
        client_max_body_size 128;
        limit_req zone=rv_alpha_read burst=15 nodelay;
        limit_req zone=rv_alpha_claim burst=2 nodelay;
        limit_req_status 429;
        proxy_cache off;
        proxy_read_timeout 8s;
        proxy_pass http://unix:/run/reverb-promo.sock:;
    }
