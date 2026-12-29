use std::collections::HashMap;
use std::ops::Deref;
use std::time::Duration;

pub use anyhow::Result;
pub use entities::*;
use rand::Rng;
use reqwest::Method;
use serde_json::{json, to_string, Value};
use tokio::sync::Mutex;
pub use tools::normalize_host;
use tools::{decrypt_host_list, decrypt_response, from_str, sign_token};

mod entities;
#[cfg(test)]
mod tests;
mod tools;

const APP_VERSION: &'static str = "2.1.14";

fn new_user_agent() -> String {
    let charset: &[u8] = b"0123456789abcdef";
    let mut rng = rand::thread_rng();
    let random_str: String = (0..9)
        .map(|_| {
            let idx = rng.gen_range(0..charset.len());
            charset[idx] as char
        })
        .collect();
    format!(
        "Mozilla/5.0 (Linux; Android 13; {} Build/TQ1A.230305.002; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/114.0.5735.196 Safari/537.36",
        random_str,
    )
}

pub(crate) fn session_headers(jwt: &str, s: &str, expiry: i64, now: i64) -> (String, String) {
    if jwt.is_empty() || now >= expiry {
        return (String::new(), String::new());
    }
    let authorization = format!("Bearer {jwt}");
    let cookie = if s.is_empty() {
        String::new()
    } else {
        format!("AVS={s}")
    };
    (authorization, cookie)
}

fn redact_secrets(query: &Value) -> String {
    let mut clone = query.clone();
    if let Some(obj) = clone.as_object_mut() {
        for key in ["password", "pwd"] {
            if obj.contains_key(key) {
                obj.insert(key.to_string(), json!("***"));
            }
        }
    }
    clone.to_string()
}

fn cookie_header(jar: &str, avs: &str) -> String {
    let mut parts: Vec<String> = jar
        .split(';')
        .map(str::trim)
        .filter(|part| !part.is_empty() && !part.starts_with("AVS="))
        .map(|part| part.to_string())
        .collect();
    if !avs.is_empty() {
        parts.push(avs.to_string());
    }
    if parts.is_empty() {
        String::new()
    } else {
        format!("{};", parts.join(";"))
    }
}

const SESSION_TTL_SECS: i64 = 3600;

#[derive(Default)]
struct LoginSession {
    jwt: String,
    s: String,
    expiry: i64,
}

pub struct Client {
    api_host: Mutex<String>,
    cdn_host: Mutex<String>,
    pub cookie: Mutex<HashMap<String, String>>,
    pub agent: Mutex<reqwest::Client>,
    session: Mutex<LoginSession>,
    user_agent: String,
}

impl Client {
    pub fn new<T>(
        api_host: T,
        cdn_host: T,
    ) -> Self
    where T: Into<String>
     {
        Self {
            api_host: Mutex::new(api_host.into()),
            cdn_host: Mutex::new(cdn_host.into()),
            cookie: Mutex::new(HashMap::<String, String>::new()),
            agent: Mutex::new(
                reqwest::ClientBuilder::new()
                    .timeout(Duration::new(30, 0))
                    .build()
                    .unwrap(),
            ),
            session: Mutex::new(LoginSession::default()),
            user_agent: new_user_agent(),
        }
    }

    pub async fn set_agent(&self, agent: reqwest::Client) {
        let mut lock = self.agent.lock().await;
        *lock = agent;
    }

    pub async fn init_cookie(&self) -> anyhow::Result<String> {
        self.request_data(Method::GET, "setting", json!({})).await?;
        // self.request_data(Method::GET, "browser_setting", json!({}))
        //     .await?;
        Ok(self.cookie_str().await)
    }

    pub async fn set_cookie(&self, cookie: &str) -> Result<()> {
        self.http_cookie(&cookie.replace(";", "\n").trim()).await?;
        Ok(())
    }

    pub async fn cookie_str(&self) -> String {
        let lock = self.cookie.lock().await;
        let mut cookies = Vec::<String>::new();
        for (k, v) in lock.deref() {
            cookies.push(format!("{}={};", k, v));
        }
        let cstr = cookies.join("");
        return cstr;
    }

    pub async fn set_api_host<T>(&self, api_host: T)
    where
        T: Into<String>,
    {
        *(self.api_host.lock().await) = api_host.into();
    }

    pub async fn get_api_host(&self) -> String {
        self.api_host.lock().await.clone()
    }

    pub async fn set_cdn_host<T>(&self, cdn_host: T)
    where
        T: Into<String>,
    {
        *(self.cdn_host.lock().await) = cdn_host.into();
    }

    pub async fn get_cdn_host(&self) -> String {
        self.cdn_host.lock().await.clone()
    }

    async fn http_cookie(&self, set_cookie_str: &str) -> Result<()> {
        let set_cookie_str: Vec<&str> = set_cookie_str
            .split("\n")
            .map(|str| str.trim())
            .filter(|str| !str.is_empty())
            .collect();
        for set_cookie in set_cookie_str {
            let set_cookie = set_cookie.split(";").nth(0).unwrap_or("");
            let set_cookie: Vec<&str> = set_cookie.split("=").collect();
            if set_cookie.len() == 2 {
                let mut lock = self.cookie.lock().await;
                lock.insert(
                    set_cookie.get(0).unwrap().to_string(),
                    set_cookie.get(1).unwrap().to_string(),
                );
                drop(lock);
            }
        }
        Ok(())
    }

    pub async fn remember_login(&self, info: &SelfInfo) {
        let mut session = self.session.lock().await;
        // 带着旧会话再次登录时，接口会返回会员资料但不再下发 jwttoken。
        // 空 token 不能覆盖仍可用的旧会话，否则收藏接口会认为未登录。
        if !info.jwttoken.is_empty() {
            session.jwt = info.jwttoken.clone();
        }
        if !info.s.is_empty() {
            session.s = info.s.clone();
        }
        if !session.jwt.is_empty() {
            session.expiry = chrono::Utc::now().timestamp() + SESSION_TTL_SECS;
        }
    }

    pub async fn restore_session(&self, jwt: String, s: String, expiry: i64) {
        let mut session = self.session.lock().await;
        session.jwt = jwt;
        session.s = s;
        session.expiry = expiry;
    }

    pub async fn clear_session(&self) {
        let mut session = self.session.lock().await;
        *session = LoginSession::default();
    }

    pub async fn session_jwt(&self) -> String {
        self.session.lock().await.jwt.clone()
    }

    pub async fn session_s(&self) -> String {
        self.session.lock().await.s.clone()
    }

    pub async fn session_expiry(&self) -> i64 {
        self.session.lock().await.expiry
    }

    pub async fn request_data(&self, method: Method, path: &str, query: Value) -> Result<String> {
        println!("method : {}", method);
        println!("path : {}", path);
        println!("query : {}", redact_secrets(&query));
        let time = chrono::Utc::now().timestamp();
        let token = sign_token(time);
        let obj = query.as_object().unwrap().clone();
        let agent = self.agent.lock().await;
        let host = self.get_api_host().await;
        let request = agent.request(method.clone(), format!("https://{}/{}", host, path));
        drop(agent);
        let request = request.header("Token", token);
        let request = request.header("Tokenparam", format!("{},{}", time, APP_VERSION));
        let request = request.header("user-agent", &self.user_agent);
        let request = request.header("accept-encoding", "gzip");
        let request = request.header("Host", host);
        let (authorization, avs_cookie) = {
            let session = self.session.lock().await;
            let now = chrono::Utc::now().timestamp();
            session_headers(&session.jwt, &session.s, session.expiry, now)
        };
        let request = if authorization.is_empty() {
            request
        } else {
            request.header("Authorization", authorization)
        };
        let request = request.header(
            "cookie",
            cookie_header(&self.cookie_str().await, &avs_cookie),
        );
        let request = match method {
            Method::GET => request.query(&obj),
            _ => request.form(&obj),
        };
        let response = request.send().await?;
        let status = response.status();
        if path == "setting" || path == "login" {
            for x in response.headers() {
                if x.0 == "set-cookie" {
                    self.http_cookie(std::str::from_utf8(x.1.as_bytes())?)
                        .await?;
                }
            }
        }
        let text = response.text().await?;
        println!("text : {}", text);
        #[cfg(test)]
        if let Ok(dir) = std::env::var("JM_DUMP_DIR") {
            let name = path.replace('/', "_");
            let _ = std::fs::write(
                std::path::Path::new(&dir).join(format!("{name}.txt")),
                format!("status={status}\n{text}"),
            );
        }
        let json: Value = from_str(&text).map_err(|err| {
            anyhow::anyhow!("HTTP {status} 响应无法解析: {err}")
        })?;
        let code = json.get("code");
        match code {
            None => return Err(anyhow::anyhow!("error response")),
            Some(code) => {
                if code.is_i64() {
                    match code.as_i64().unwrap() {
                        200 => {}
                        _ => {
                            return match json.get("errorMsg") {
                                None => Err(anyhow::anyhow!("unknown error")),
                                Some(msg) => {
                                    if msg.is_string() {
                                        Err(anyhow::anyhow!(msg.as_str().unwrap().to_string()))
                                    } else {
                                        Err(anyhow::anyhow!("unknown error"))
                                    }
                                }
                            };
                        }
                    }
                } else {
                    return Err(anyhow::anyhow!("code not is number"));
                }
            }
        }
        if path == "browser_setting" {
            return Ok(to_string(&json.get("data"))?);
        }
        match json.get("data") {
            None => Err(anyhow::anyhow!("data error 2")),
            Some(data) => {
                if data.is_string() {
                    let data = data.as_str().unwrap();
                    let data = decrypt_response(data, time, path)?;
                    Ok(data)
                } else {
                    Err(anyhow::anyhow!("data error 3"))
                }
            }
        }
    }

    async fn request<T: for<'de> serde::Deserialize<'de>>(
        &self,
        method: Method,
        path: &str,
        query: Value,
    ) -> Result<T> {
        let response = self.request_data(method, path, query).await?;
        println!("response : {}", response);
        Ok(from_str(&response)?)
    }

    pub async fn login(&self, username: String, password: String) -> Result<SelfInfo> {
        let info: SelfInfo = self
            .request(
                Method::POST,
                "login",
                json!({
                    "username": username,
                    "password": password,
                }),
            )
            .await?;
        let info = info.normalize();
        self.remember_login(&info).await;
        Ok(info)
    }

    pub async fn categories(&self) -> Result<CategoryData> {
        Ok(self.request(Method::GET, "categories", json!({})).await?)
    }

    pub async fn latest(&self) -> Result<Vec<ComicSimple>> {
        Ok(self.request(Method::GET, "latest", json!({})).await?)
    }

    pub async fn comics(
        &self,
        categories_slug: String,
        sort_by: SortBy,
        page: i64,
    ) -> Result<SearchPage<ComicSimple>> {
        Ok(self
            .request(
                Method::GET,
                "categories/filter",
                json!({
                    "page": page,
                    "order": "",
                    "c": categories_slug,
                    "o": sort_by,
                }),
            )
            .await?)
    }

    pub async fn comics_search(
        &self,
        search_query: String,
        sort_by: SortBy,
        page: i64,
    ) -> Result<SearchPage<ComicSimple>> {
        Ok(self
            .request(
                Method::GET,
                "search",
                json!({
                    "page":page,
                    "search_query": search_query,
                    "o":sort_by,
                }),
            )
            .await?)
    }

    pub async fn album(&self, id: i64) -> Result<ComicAlbumResponse> {
        Ok(self
            .request(
                Method::GET,
                "album",
                json!({
                    "comicName":"",
                    "id":id,
                }),
            )
            .await?)
    }

    pub async fn chapter(&self, id: i64) -> Result<ComicChapterResponse> {
        Ok(self
            .request(
                Method::GET,
                "chapter",
                json!({
                    "id":id,
                }),
            )
            .await?)
    }

    pub async fn comment(&self, aid: i64, comment: String) -> Result<CommentResponse> {
        Ok(self
            .request(
                Method::POST,
                "comment",
                json!({
                    "comment":comment,
                    "aid":aid,
                }),
            )
            .await?)
    }

    pub async fn child_comment(
        &self,
        aid: i64,
        comment: String,
        comment_id: i64,
    ) -> Result<CommentResponse> {
        Ok(self
            .request(
                Method::POST,
                "comment",
                json!({
                    "comment":comment,
                    "comment_id":comment_id,
                    "aid":aid,
                }),
            )
            .await?)
    }

    pub async fn comic_cover_url_3x4(&self, comic_id: i64) -> String {
        format!(
            "https://{}/media/albums/{}_3x4.jpg",
            self.get_cdn_host().await,
            comic_id
        )
    }

    pub async fn comic_cover_url_square(&self, comic_id: i64) -> String {
        format!(
            "https://{}/media/albums/{}.jpg",
            self.get_cdn_host().await,
            comic_id
        )
    }

    pub async fn comic_page_url(&self, id: i64, name: String) -> String {
        format!(
            "https://{}/media/photos/{}/{}?v=",
            self.get_cdn_host().await,
            id,
            name,
        )
    }

    // cnd host or api host all allow
    pub async fn photo_url(&self, photo_name: String) -> String {
        format!(
            "https://{}/media/users/{}",
            self.get_cdn_host().await,
            photo_name
        )
    }

    pub async fn videos(&self, sort_by: SortBy, page: i64) -> Result<Page<VideoSimple>> {
        Ok(self
            .request(
                Method::GET,
                "videos",
                json!({
                    "o": sort_by,
                    "page": page,
                }),
            )
            .await?)
    }

    // 评论
    pub async fn forum(
        &self,
        mode: Option<String>,
        aid: Option<i64>,
        uid: Option<i64>,
        page: i64,
    ) -> Result<Page<Comment>> {
        self
            .request(
                Method::GET,
                "forum",
                json!({
                    "mode": if let Some(mode) = mode {
                        mode
                    } else {
                        "undefined".to_string()
                    },
                    "aid": if let Some(aid) = aid {
                        aid.to_string()
                    } else {
                        "".to_string()
                    },
                    "uid": if let Some(uid) = uid {
                        uid.to_string()
                    } else {
                        "".to_string()
                    },
                    "page": page,
                }),
            )
            .await
    }

    pub async fn set_favorite(&self, aid: i64) -> Result<ActionResponse> {
        Ok(self
            .request(
                Method::POST,
                "favorite",
                json!({
                    "aid": aid,
                }),
            )
            .await?)
    }

    pub async fn favorites(
        &self,
        folder_id: i64,
        page: i64,
        o: FavoritesOrder,
    ) -> Result<Favorite> {
        Ok(self
            .request(
                Method::GET,
                "favorite",
                json!({
                    "folder_id": folder_id,
                    "page": page,
                    "o": o,
                }),
            )
            .await?)
    }

    pub async fn favorites_intro(&self) -> Result<FFPage> {
        Ok(self
            .request(
                Method::GET,
                "favorite",
                json!({
                    "folder_id": 0,
                    "o": FavoritesOrder::Mr,
                }),
            )
            .await?)
    }

    pub async fn create_favorite_folder(&self, name: String) -> Result<()> {
        let rsp: JmActionResponse = self
            .request(
                Method::POST,
                "favorite_folder",
                json!({
                    "type":"add",
                    "folder_name":name,
                }),
            )
            .await?;
        match rsp.status {
            ActionStatus::Ok => Ok(()),
            ActionStatus::Fail => Err(anyhow::Error::msg(rsp.msg)),
        }
    }

    pub async fn delete_favorite_folder(&self, folder_id: i64) -> Result<()> {
        let rsp: JmActionResponse = self
            .request(
                Method::POST,
                "favorite_folder",
                json!({
                    "type":"del",
                    "folder_id":folder_id,
                }),
            )
            .await?;
        match rsp.status {
            ActionStatus::Ok => Ok(()),
            ActionStatus::Fail => Err(anyhow::Error::msg(rsp.msg)),
        }
    }

    pub async fn rename_favorite_folder(&self, folder_id: i64, name: &str) -> Result<()> {
        let rsp: JmActionResponse = self
            .request(
                Method::POST,
                "favorite_folder",
                json!({
                    "type":"edit",
                    "folder_id":folder_id,
                    "folder_name": name,
                }),
            )
            .await?;
        match rsp.status {
            ActionStatus::Ok => Ok(()),
            ActionStatus::Fail => Err(anyhow::Error::msg(rsp.msg)),
        }
    }

    pub async fn comic_favorite_folder_move(&self, comic_id: i64, folder_id: i64) -> Result<()> {
        let rsp: JmActionResponse = self
            .request(
                Method::POST,
                "favorite_folder",
                json!({
                    "type":"move",
                    "folder_id":folder_id,
                    "aid":comic_id,
                }),
            )
            .await?;
        match rsp.status {
            ActionStatus::Ok => Ok(()),
            ActionStatus::Fail => Err(anyhow::Error::msg(rsp.msg)),
        }
    }

    pub async fn games(&self, page: i64) -> Result<GamePage> {
        Ok(self
            .request(
                Method::GET,
                "games",
                json!({
                    "page": page,
                }),
            )
            .await?)
    }

    pub async fn watch_list(&self, page: i64) -> Result<Page<ComicSimple>> {
        Ok(self
            .request(
                Method::GET,
                "watch_list",
                json!({
                    "page": page,
                }),
            )
            .await?)
    }

    pub async fn comment_vote(&self, cid: i64) -> Result<ActionResponse> {
        Ok(self
            .request(
                Method::POST,
                "comment_vote",
                json!({
                    "c_id": cid,
                }),
            )
            .await?)
    }

    pub async fn daily_chk(&self, user_id: i64, daily_id: i64) -> Result<DailyChk> {
        Ok(self
            .request(
                Method::POST,
                "daily_chk",
                json!({
                    "user_id": user_id,
                    "daily_id": daily_id
                }),
            )
            .await?)
    }

    pub async fn daily_table(&self, user_id: i64) -> Result<Daily> {
        Ok(self
            .request(
                Method::GET,
                "daily",
                json!({
                    "user_id": user_id,
                }),
            )
            .await?)
    }

    pub async fn favorite(&self) -> Result<Favorite> {
        Ok(self.request(Method::GET, "favorite", json!({})).await?)
    }

    pub async fn tags_favorite(&self) -> Result<String> {
        Ok(self
            .request(Method::GET, "tags_favorite", json!({}))
            .await?)
    }

    pub async fn favorite_folder(&self) -> Result<String> {
        Ok(self
            .request(
                Method::GET,
                "favorite_folder",
                json!({
                    "page": 0,
                }),
            )
            .await?)
    }

    pub async fn week_filter(&self, category_id: &str, type_id: &str, page: i64) -> Result<Page<ComicSimple>> {
        let mut query = json!({
            "page": page,
        });
        if category_id != "" {
            if let Value::Object(ref mut map) = query {
                map.insert("id".to_string(), json!(category_id));
            }
        }
        if type_id != "" {
            if let Value::Object(ref mut map) = query {
                map.insert("type".to_string(), json!(type_id));
            }
        }
        Ok(self
            .request(
                Method::GET,
                "week/filter",
                query,
            )
            .await?)
    }

    // page 恒传 0 即可
    pub async fn week(&self, page: i64) -> Result<WeekData> {
        Ok(self
            .request(
                Method::GET,
                "week",
                json!({
                    "page": page,
                }),
            )
            .await?)
    }

    pub async fn fetch_api_hosts(&self) -> Result<Vec<String>> {
        const URLS: [&str; 3] = [
            "https://rup4a04-c02.tos-cn-hongkong.bytepluses.com/newsvr-2025.txt",
            "https://rup4a04-c01.tos-ap-southeast-1.bytepluses.com/newsvr-2025.txt",
            "https://rup4a04-c03.tos-cn-beijing.bytepluses.com.cn/newsvr-2025.txt",
        ];
        let agent = self.agent.lock().await.clone();
        let mut errors = Vec::new();
        for url in URLS {
            match agent.get(url).send().await {
                Ok(response) => {
                    if !response.status().is_success() {
                        errors.push(format!("{} {}", url, response.status()));
                        continue;
                    }
                    match response.text().await {
                        Ok(body) => match decrypt_host_list(&body) {
                            Ok(hosts) if !hosts.is_empty() => return Ok(hosts),
                            Ok(_) => errors.push(format!("{} empty", url)),
                            Err(err) => errors.push(format!("{} {}", url, err)),
                        },
                        Err(err) => errors.push(format!("{} {}", url, err)),
                    }
                }
                Err(err) => errors.push(format!("{} {}", url, err)),
            }
        }
        Err(anyhow::anyhow!(
            "无法获取 API 分流: {}",
            errors.join("; ")
        ))
    }

    pub async fn fetch_image_hosts(&self) -> Result<Vec<String>> {
        let mut hosts = Vec::new();
        let mut last_error = String::new();
        for key in 1..=4 {
            for _ in 0..2 {
                let query = json!({
                    "app_img_shunt": key.to_string(),
                    "lang": "TW",
                    "t": chrono::Utc::now().timestamp(),
                });
                match self.request::<Value>(Method::GET, "setting", query).await {
                    Ok(value) => {
                        if let Some(raw) = value.get("img_host").and_then(|item| item.as_str()) {
                            let host = normalize_host(raw);
                            if !host.is_empty() && !hosts.iter().any(|item| item == &host) {
                                hosts.push(host);
                            }
                        }
                    }
                    Err(err) => last_error = err.to_string(),
                }
            }
        }
        if hosts.is_empty() {
            if last_error.is_empty() {
                Err(anyhow::anyhow!("无法获取图片分流"))
            } else {
                Err(anyhow::anyhow!("无法获取图片分流: {}", last_error))
            }
        } else {
            Ok(hosts)
        }
    }

}
