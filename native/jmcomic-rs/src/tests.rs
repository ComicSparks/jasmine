use serde_json::json;

use crate::{Client, FavoritesOrder, SortBy};
use crate::{Method, Result};
use crate::tools::decrypt_jm;

/// 打印结果
fn print<T: serde::Serialize>(result: Result<T>) {
    match result {
        Ok(data) => println!("{}", serde_json::to_string(&data).unwrap()),
        Err(err) => panic!("{}", err),
    }
}

async fn client() -> Client {
    let client = Client::new(
        "www.cdnutc.cc",
        "cdn-msp.jmdanjonproxy.vip",
    );
    match std::env::var("PROXY") {
        Ok(proxy) => {
            client
                .set_agent(
                    reqwest::Client::builder()
                        .proxy(reqwest::Proxy::all(proxy).unwrap())
                        .build()
                        .unwrap(),
                )
                .await;
        }
        Err(_) => {}
    };
    client
}

#[tokio::test]
async fn request_data() {
    let rsp = client()
        .await
        .request_data(Method::GET, "setting", json!({}))
        .await;
    match rsp {
        Ok(text) => println!("{}", text),
        Err(err) => panic!("{}", err),
    }
}

async fn login_client() -> Client {
    let username = std::env::var("USERNAME").unwrap_or_else(|_| String::from("username"));
    let password = std::env::var("PASSWORD").unwrap_or_else(|_| String::from("password"));
    let client = client().await;
    client.login(username, password).await.unwrap();
    client
}

fn repo_tmp() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../tmp")
}

fn read_account(path: &std::path::Path) -> (String, String) {
    let text = std::fs::read_to_string(path).unwrap_or_else(|err| {
        panic!("无法读取 {}: {err}", path.display())
    });
    let mut username = String::new();
    let mut password = String::new();
    for line in text.lines() {
        let line = line.trim();
        if let Some(value) = line.strip_prefix("username=") {
            username = value.trim().to_string();
        } else if let Some(value) = line.strip_prefix("password=") {
            password = value.trim().to_string();
        }
    }
    if username.is_empty() || password.is_empty() {
        panic!("account.ini 缺少 username 或 password");
    }
    (username, password)
}

#[tokio::test]
async fn login_with_account_ini() {
    let tmp = repo_tmp();
    let (username, password) = read_account(&tmp.join("account.ini"));
    std::env::set_var("JM_DUMP_DIR", &tmp);
    let client = client().await;
    let setting = client
        .request_data(Method::GET, "setting", json!({}))
        .await;
    if let Err(err) = &setting {
        let _ = std::fs::write(tmp.join("login_error.txt"), format!("setting: {err:?}"));
    }
    setting.expect("setting");
    match client.login(username, password).await {
        Ok(info) => {
            let body = serde_json::to_string_pretty(&info).unwrap();
            std::fs::write(tmp.join("login_response.json"), body).unwrap();
            let _ = std::fs::remove_file(tmp.join("login_error.txt"));
            assert!(!info.username.is_empty());
            assert!(info.uid > 0);
        }
        Err(err) => {
            std::fs::write(tmp.join("login_error.txt"), format!("{err:?}")).unwrap();
            panic!("{err}");
        }
    }
}

#[tokio::test]
async fn login_request_data() {
    match login_client()
        .await
        .request_data(Method::GET, "favorite", json!({"page":1}))
        .await
    {
        Ok(text) => println!("{}", text),
        Err(err) => panic!("{}", err),
    }
}

#[tokio::test]
async fn categories() {
    print(client().await.categories().await)
}

#[tokio::test]
async fn latest() {
    print(client().await.latest().await)
}

#[tokio::test]
async fn comics() {
    print(
        client()
            .await
            .comics("".to_string(), SortBy::Default, 1)
            .await,
    )
}

#[tokio::test]
async fn album() {
    print(login_client().await.album(562494).await)
}

#[tokio::test]
async fn chapter() {
    print(login_client().await.chapter(215435).await)
}

#[tokio::test]
async fn videos() {
    print(client().await.videos(SortBy::View, 2).await)
}

#[tokio::test]
async fn forum() {
    print(client().await.forum(None, None, None, 100).await)
}

#[tokio::test]
async fn set_favorite() {
    print(login_client().await.set_favorite(302608).await);
}

#[tokio::test]
async fn favorites() {
    print(
        login_client()
            .await
            .favorites(0, 1, FavoritesOrder::Mp)
            .await,
    );
}

#[tokio::test]
async fn favorites_intro() {
    print(login_client().await.favorites_intro().await);
}

#[tokio::test]
async fn create_favorite_folder() {
    print(
        login_client()
            .await
            .create_favorite_folder("MY_FOLDER".to_string())
            .await,
    );
}

#[tokio::test]
async fn games() {
    print(client().await.games(1).await);
}

#[tokio::test]
async fn comics_search() {
    print(
        client()
            .await
            .comics_search("ABC".to_owned(), SortBy::Default, 1)
            .await,
    );
}

#[tokio::test]
async fn comment_vote() {
    print(login_client().await.comment_vote(5289333).await);
}

#[tokio::test]
async fn test() {
    let client = login_client().await;
    client.favorite().await.unwrap();
}

#[tokio::test]
async fn remember_login_keeps_jwt_when_relogin_omits_it() {
    let client = client().await;
    let mut first = crate::SelfInfo::default();
    first.jwttoken = "kept-token".to_string();
    first.s = "old-s".to_string();
    client.remember_login(&first).await;
    let expiry = client.session_expiry().await;

    let mut again = crate::SelfInfo::default();
    again.s = "new-s".to_string();
    client.remember_login(&again).await;

    assert_eq!(client.session_jwt().await, "kept-token");
    assert_eq!(client.session_s().await, "new-s");
    assert!(client.session_expiry().await >= expiry);
}

#[test]
fn test_decode() {
    let data = "";
    let time = 1738335396;
    let json = decrypt_jm(
        data,
        time,
    ).unwrap();
    println!("{}", json);
}

#[tokio::test]
async fn test_daily() {
    let client = login_client().await;
    let user_id = 123456;
    let table = client.daily_table(user_id).await.unwrap();
    let daily_id = table.daily_id;
    let mut signed = Option::<bool>::None;
    for x in &table.record {
        for y in x {
            if y.signed.is_some() {
                signed = y.signed;
            }
        }
    }
    if let Some(signed) = signed {
        if !signed {
            print(client.daily_chk(user_id, daily_id).await);
        }
    }
}

#[tokio::test]
async fn week_filter() {
    let rsp = client()
        .await
        .week_filter("", "", 0)
        // .week_filter("192", "manga", 0)
        .await;
    print(rsp);
}

#[tokio::test]
async fn week() {
    let rsp = client()
        .await
        .week(0)
        .await;
    print(rsp);
}
