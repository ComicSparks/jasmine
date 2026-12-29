use serde_derive::Deserialize;
use serde_derive::Serialize;
use std::fmt::{Display, Formatter};
use std::num::ParseIntError;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CategoryData {
    pub categories: Vec<Category>,
    pub blocks: Vec<Block>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Category {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub id: i64,
    pub name: String,
    pub slug: String,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total_albums: i64,
    #[serde(rename = "type")]
    pub type_field: Option<String>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Block {
    pub title: String,
    pub content: Vec<String>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SearchPage<T> {
    pub search_query: String,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total: i64,
    pub content: Vec<T>,
    #[serde(deserialize_with = "fuzzy_option_i64", default = "default_option_i64")]
    pub redirect_aid: Option<i64>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ComicSimple {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub id: i64,
    pub author: String,
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub description: String,
    pub name: String,
    pub image: String,
    pub category: CategorySimple,
    pub category_sub: CategorySimple,
    #[serde(deserialize_with = "fuzzy_option_i64", default = "default_option_i64")]
    pub update_at: Option<i64>,
    #[serde(deserialize_with = "fuzzy_option_i64", default = "default_option_i64")]
    pub addtime: Option<i64>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CategorySimple {
    pub id: Option<String>,
    pub title: Option<String>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ComicAlbumResponse {
    pub id: i64,
    pub name: String,
    pub author: Vec<String>,
    pub images: Vec<String>,
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub description: String,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total_views: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub likes: i64,
    pub series: Vec<Series>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub series_id: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub comment_total: i64,
    pub tags: Vec<String>,
    pub works: Vec<String>,
    // pub actors: Vec<Value>,
    pub related_list: Vec<RelatedList>,
    pub liked: bool,
    pub is_favorite: bool,
    #[serde(deserialize_with = "fuzzy_option_i64", default = "default_option_i64")]
    pub addtime: Option<i64>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ComicChapterResponse {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub id: i64,
    pub series: Vec<Series>,
    pub tags: String,
    pub name: String,
    pub images: Vec<String>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub series_id: i64,
    pub is_favorite: bool,
    pub liked: bool,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Series {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub id: i64,
    pub name: String,
    pub sort: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct RelatedList {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub id: i64,
    pub author: String,
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub description: String,
    pub name: String,
    pub image: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Page<T> {
    pub list: Vec<T>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total: i64,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CountPage<T> {
    pub list: Vec<T>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub count: i64,
}


#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Favorite {
    pub list: Vec<ComicSimple>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub count: i64,
    #[serde(default = "default_vec")]
    pub folder_list: Vec<FavoriteFolderItem>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct FavoriteFolderItem {
    #[serde(deserialize_with = "fuzzy_i64", rename = "FID")]
    pub fid: i64,
    #[serde(deserialize_with = "fuzzy_i64", rename = "UID")]
    pub uid: i64,
    pub name: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct VideoSimple {
    pub id: String,
    pub photo: String,
    pub title: String,
    pub tags: Vec<String>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Comment {
    // 仅主要评论
    #[serde(
        deserialize_with = "fuzzy_i64",
        default = "default_i64",
        rename = "AID"
    )]
    pub aid: i64,
    // 仅主要评论
    // #[serde(rename = "BID")]
    // pub bid: Value,
    #[serde(deserialize_with = "fuzzy_i64", rename = "CID")]
    pub cid: i64,
    #[serde(deserialize_with = "fuzzy_i64", rename = "UID")]
    pub uid: i64,
    pub username: String,
    pub nickname: String,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub likes: i64,
    pub gender: String,
    pub update_at: String,
    pub addtime: String,
    #[serde(deserialize_with = "fuzzy_i64", rename = "parent_CID")]
    pub parent_cid: i64,
    pub expinfo: Expinfo,
    // 仅主要评论, 文章名字
    #[serde(default = "default_string")]
    pub name: String,
    pub content: String,
    pub photo: String,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub spoiler: i64,
    // 仅主要评论, 还是错别字
    #[serde(default = "default_vec")]
    pub replys: Vec<Comment>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Expinfo {
    pub level_name: String,
    pub level: i64,
    #[serde(rename = "nextLevelExp")]
    pub next_level_exp: i64,
    pub exp: String,
    #[serde(rename = "expPercent")]
    pub exp_percent: f64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub uid: i64,
    pub badges: Vec<Badge>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Badge {
    pub content: String,
    pub name: String,
    pub id: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SelfInfo {
    #[serde(default, deserialize_with = "lenient_i64")]
    pub uid: i64,
    #[serde(default, deserialize_with = "lenient_string")]
    pub username: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub email: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub emailverified: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub photo: String,
    /// 新接口不再返回顶层 fname，名字在 jwttoken 的 SESSION 里。
    #[serde(default, deserialize_with = "lenient_string")]
    pub fname: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub gender: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub message: String,
    #[serde(default, deserialize_with = "lenient_i64")]
    pub coin: i64,
    #[serde(default, deserialize_with = "lenient_i64")]
    pub album_favorites: i64,
    #[serde(default, deserialize_with = "lenient_string")]
    pub s: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub level_name: String,
    #[serde(default, deserialize_with = "lenient_i64")]
    pub level: i64,
    #[serde(default, rename = "nextLevelExp", deserialize_with = "lenient_i64")]
    pub next_level_exp: i64,
    #[serde(default, deserialize_with = "lenient_string")]
    pub exp: String,
    #[serde(default, rename = "expPercent", deserialize_with = "lenient_f64")]
    pub exp_percent: f64,
    #[serde(default, deserialize_with = "lenient_badges")]
    pub badges: Vec<Badge>,
    #[serde(default, deserialize_with = "lenient_i64")]
    pub album_favorites_max: i64,
    #[serde(default, deserialize_with = "lenient_bool")]
    pub ad_free: bool,
    #[serde(default, deserialize_with = "lenient_string")]
    pub ad_free_before: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub charge: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub jar: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub invitation_qrcode: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub invitation_url: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub invited_cnt: String,
    #[serde(default, deserialize_with = "lenient_string")]
    pub jwttoken: String,
}

impl SelfInfo {
    pub(crate) fn normalize(mut self) -> Self {
        if self.fname.is_empty() {
            if let Some(fname) = jwt_session_string(&self.jwttoken, "fname") {
                self.fname = fname;
            }
        }
        self
    }
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FavoriteFolder {
    #[serde(rename = "0")]
    pub n0: String,
    #[serde(rename = "FID")]
    pub fid: String,
    #[serde(rename = "1")]
    pub n1: String,
    #[serde(rename = "UID")]
    pub uid: String,
    #[serde(rename = "2")]
    pub n2: String,
    pub name: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ActionResponse {
    pub status: String,
    pub msg: String,
    #[serde(rename = "type")]
    pub action_type: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CommentResponse {
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub msg: String,
    pub status: String,
    pub aid: i64,
    pub cid: i64,
    pub spoiler: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GamePage {
    pub games: Vec<Game>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub games_total: i64,
    pub categories: Vec<GameCategory>,
    pub hot_games: Vec<Game>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Game {
    #[serde(deserialize_with = "fuzzy_i64")]
    pub gid: i64,
    pub title: String,
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub description: String,
    pub tags: String,
    pub link: String,
    pub link_title: String,
    pub photo: String,
    #[serde(rename = "type")]
    pub game_type: Vec<String>,
    pub categories: GameCategory,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub update_at: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total_clicks: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub order_rank: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub status: i64,
    pub show_lang: Vec<String>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GameCategory {
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub name: String,
    #[serde(deserialize_with = "null_string", default = "default_string")]
    pub slug: String,
}

/////////////////////

macro_rules! enum_str {
    ($name:ident { $($variant:ident($str:expr), )* }) => {
        #[derive(Clone, Copy, Debug, Eq, PartialEq)]
        pub enum $name {
            $($variant,)*
        }

        impl $name {
            pub fn as_str(&self) -> &'static str {
                match self {
                    $( $name::$variant => $str, )*
                }
            }
        }

        impl Display for $name {
            fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
                match self {
                    $( $name::$variant => write!(f,"{}",$str), )*
                }
            }
        }

        impl ::serde::Serialize for $name {
            fn serialize<S>(&self, serializer: S) -> Result<S::Ok, S::Error>
                where S: ::serde::Serializer,
            {
                // 将枚举序列化为字符串。
                serializer.serialize_str(match *self {
                    $( $name::$variant => $str, )*
                })
            }
        }

        impl<'de> ::serde::Deserialize<'de> for $name {
            fn deserialize<D>(deserializer: D) -> Result<Self, D::Error>
                where D: ::serde::Deserializer<'de>,
            {
                struct Visitor;

                impl<'de> ::serde::de::Visitor<'de> for Visitor {
                    type Value = $name;

                    fn expecting(&self, formatter: &mut ::std::fmt::Formatter) -> ::std::fmt::Result {
                        write!(formatter, "a string for {}", stringify!($name))
                    }

                    fn visit_str<E>(self, value: &str) -> Result<$name, E>
                        where E: ::serde::de::Error,
                    {
                        match value {
                            $( $str => Ok($name::$variant), )*
                            _ => Err(E::invalid_value(::serde::de::Unexpected::Other(
                                &format!("unknown {} variant: {}", stringify!($name), value)
                            ), &self)),
                        }
                    }
                }

                // 从字符串反序列化枚举。
                deserializer.deserialize_str(Visitor)
            }
        }
    }
}

enum_str!(SortBy {
    Default(""),
    New("mr"),
    Favourite("tf"),
    View("mv"),
    ViewDay("mv_t"),
    ViewWeek("mv_w"),
    ViewMonth("mv_m"),
});

enum_str!(FavoritesOrder {
    Mr("mr"),
    Mp("mp"),
});

enum_str!(ActionStatus {
    Ok("ok"),
    Fail("fail"),
});

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct JmActionResponse {
    pub status: ActionStatus,
    pub msg: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct FFPage {
    pub list: Vec<ComicSimple>,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub total: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub count: i64,
    pub folder_list: Vec<FavoriteFolder>,
}

////////////////

fn null_string<'de, D>(d: D) -> std::result::Result<String, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    if value.is_null() {
        Ok(String::default())
    } else if value.is_string() {
        Ok(value.as_str().unwrap().to_string())
    } else {
        Err(serde::de::Error::custom("type error"))
    }
}

fn fuzzy_i64<'de, D>(d: D) -> std::result::Result<i64, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    if value.is_i64() {
        Ok(value.as_i64().unwrap())
    } else if value.is_string() {
        let str = value.as_str().unwrap();
        let from: std::result::Result<i64, ParseIntError> = std::str::FromStr::from_str(str);
        match from {
            Ok(from) => Ok(from),
            Err(_) => Err(serde::de::Error::custom("parse error")),
        }
    } else {
        Err(serde::de::Error::custom("type error"))
    }
}

fn fuzzy_option_i64<'de, D>(d: D) -> std::result::Result<Option<i64>, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    if value.is_null() {
        Ok(None)
    } else if value.is_i64() {
        Ok(Some(value.as_i64().unwrap()))
    } else if value.is_string() {
        let str = value.as_str().unwrap();
        let from: std::result::Result<i64, ParseIntError> = std::str::FromStr::from_str(str);
        match from {
            Ok(from) => Ok(Some(from)),
            Err(_) => Err(serde::de::Error::custom("parse error")),
        }
    } else {
        Err(serde::de::Error::custom("type error"))
    }
}

fn lenient_string<'de, D>(d: D) -> std::result::Result<String, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    Ok(value_to_string(&value))
}

fn lenient_i64<'de, D>(d: D) -> std::result::Result<i64, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    Ok(value_to_i64(&value))
}

fn lenient_f64<'de, D>(d: D) -> std::result::Result<f64, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    Ok(value_to_f64(&value))
}

fn lenient_bool<'de, D>(d: D) -> std::result::Result<bool, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    Ok(value_to_bool(&value))
}

fn lenient_badges<'de, D>(d: D) -> std::result::Result<Vec<Badge>, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let value: serde_json::Value = serde::Deserialize::deserialize(d)?;
    let serde_json::Value::Array(items) = value else {
        return Ok(Vec::new());
    };
    Ok(items
        .into_iter()
        .filter_map(|item| serde_json::from_value::<Badge>(item).ok())
        .collect())
}

fn value_to_string(value: &serde_json::Value) -> String {
    match value {
        serde_json::Value::Null => String::new(),
        serde_json::Value::String(text) => text.clone(),
        serde_json::Value::Number(number) => number.to_string(),
        serde_json::Value::Bool(flag) => flag.to_string(),
        other => other.to_string(),
    }
}

fn value_to_i64(value: &serde_json::Value) -> i64 {
    match value {
        serde_json::Value::Number(number) => number
            .as_i64()
            .or_else(|| number.as_u64().map(|item| item as i64))
            .or_else(|| number.as_f64().map(|item| item as i64))
            .unwrap_or(0),
        serde_json::Value::String(text) => text
            .trim()
            .parse::<i64>()
            .ok()
            .or_else(|| text.trim().parse::<f64>().ok().map(|item| item as i64))
            .unwrap_or(0),
        serde_json::Value::Bool(flag) => {
            if *flag {
                1
            } else {
                0
            }
        }
        _ => 0,
    }
}

fn value_to_f64(value: &serde_json::Value) -> f64 {
    match value {
        serde_json::Value::Number(number) => number.as_f64().unwrap_or(0.0),
        serde_json::Value::String(text) => text.trim().parse::<f64>().unwrap_or(0.0),
        serde_json::Value::Bool(flag) => {
            if *flag {
                1.0
            } else {
                0.0
            }
        }
        _ => 0.0,
    }
}

fn value_to_bool(value: &serde_json::Value) -> bool {
    match value {
        serde_json::Value::Bool(flag) => *flag,
        serde_json::Value::Number(number) => number.as_i64().unwrap_or(0) != 0,
        serde_json::Value::String(text) => {
            matches!(
                text.trim().to_ascii_lowercase().as_str(),
                "1" | "true" | "yes"
            )
        }
        _ => false,
    }
}

fn jwt_session_string(token: &str, key: &str) -> Option<String> {
    let payload = token.split('.').nth(1)?;
    let bytes = decode_jwt_part(payload)?;
    let value: serde_json::Value = serde_json::from_slice(&bytes).ok()?;
    let text = value
        .get("SESSION")
        .and_then(|session| session.get(key))
        .or_else(|| value.get(key))?;
    let text = value_to_string(text);
    if text.is_empty() {
        None
    } else {
        Some(text)
    }
}

fn decode_jwt_part(part: &str) -> Option<Vec<u8>> {
    let padded = match part.len() % 4 {
        2 => format!("{part}=="),
        3 => format!("{part}="),
        _ => part.to_string(),
    };
    base64::decode_config(&padded, base64::STANDARD)
        .or_else(|_| base64::decode_config(&padded, base64::URL_SAFE))
        .or_else(|_| base64::decode_config(part, base64::URL_SAFE_NO_PAD))
        .ok()
}

fn default_string() -> String {
    String::default()
}

fn default_i64() -> i64 {
    0
}

fn default_option_i64() -> Option<i64> {
    None
}

fn default_vec<T>() -> Vec<T> {
    vec![]
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Daily {
    pub daily_id: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub three_days_coin: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub three_days_exp: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub seven_days_coin: i64,
    #[serde(deserialize_with = "fuzzy_i64")]
    pub seven_days_exp: i64,
    #[serde(default = "default_string")]
    pub event_name: String,
    #[serde(default = "default_string")]
    pub background_pc: String,
    #[serde(default = "default_string")]
    pub background_phone: String,
    #[serde(rename = "currentProgress", default = "default_string")]
    pub current_progress: String,
    #[serde(default = "default_vec")]
    pub record: Vec<Vec<DailyRecord>>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DailyRecord {
    pub date: String,
    pub signed: Option<bool>,
    pub bonus: bool,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DailyChk {
    pub msg: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct WeekData {
    pub categories: Vec<WeekCategory>,
    #[serde(rename = "type")]
    pub type_field: Vec<WeekType>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct WeekCategory {
    pub id: String,
    pub time: String,
    pub title: String,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct WeekType {
    pub id: String,
    pub title: String,
}

#[cfg(test)]
mod tests {
    use super::SelfInfo;

    const LOGIN_RESPONSE: &str = r#"{"uid":"2438354","username":"123","email":"123@qq.com","emailverified":"yes","photo":"nopic-Male.gif?v=0","gender":"Male","message":"Welcome intel1080!","coin":"9895","album_favorites":12,"s":"f23aa5ea52e95e6aaf50526bd345e7a5","level_name":"蒼之風雲","level":7,"nextLevelExp":14175,"exp":"11495","expPercent":81.09347442680776,"badges":[],"album_favorites_max":3000,"ad_free":false,"ad_free_before":"0000-00-00 00:00:00","charge":"0/30","jar":"0/2","invitation_qrcode":"https://18comic.vip/uiqrcode?uicode=94c44be354","invitation_url":"https://18comic.vip/signup?uicode=94c44be354","invited_cnt":"0","jwttoken":"eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJTRVNTSU9OIjp7ImltZ19ob3N0IjoxLCJsYW5ndWFnZSI6ImNuX0NUIiwidWlkIjoyNDM4MzU0LCJ1c2VybmFtZSI6ImludGVsMTA4MCIsImVtYWlsIjoiODE1Mzk4MDEzQHFxLmNvbSIsImVtYWlsdmVyaWZpZWQiOiJ5ZXMiLCJmbmFtZSI6IiIsImdlbmRlciI6Ik1hbGUiLCJtZXNzYWdlIjoiV2VsY29tZSBpbnRlbDEwODAhIiwibm9hZHN0aW1lIjoiMDAwMC0wMC0wMCAwMDowMDowMCIsInBob3RvIjoibm9waWMtTWFsZS5naWYiLCJ1cGRhdGVfYXQiOiIwIiwidXNlcl90YWdfYmxvY2siOnsiYmxvY2tlZF90YWdzIjoiIiwibGFzdF9jb25maXJtX2F0IjpudWxsLCJibG9ja2VkX2xpc3QiOltdLCJuZXh0X2VkaXRhYmxlX2F0IjpudWxsLCJsb2FkZWQiOjF9fSwiZXhwIjoxODI4NzczNjg0fQ==.qXyzfWTZH1UDzyWwrdgH+pklLR4+2Lv4EfUY7WIiiQc="}"#;

    #[test]
    fn login_response_without_top_level_fname() {
        let info: SelfInfo = serde_json::from_str(LOGIN_RESPONSE).unwrap();
        let info = info.normalize();
        assert_eq!(info.uid, 2438354);
        assert_eq!(info.username, "123");
        assert_eq!(info.coin, 9895);
        assert_eq!(info.album_favorites, 12);
        assert_eq!(info.level, 7);
        assert_eq!(info.next_level_exp, 14175);
        assert_eq!(info.exp, "11495");
        assert!((info.exp_percent - 81.09347442680776).abs() < 0.0001);
        assert_eq!(info.album_favorites_max, 3000);
        assert!(!info.ad_free);
        assert_eq!(info.charge, "0/30");
        assert_eq!(info.jar, "0/2");
        assert_eq!(info.invited_cnt, "0");
        assert_eq!(info.fname, "");
    }

    #[test]
    fn login_response_session_headers() {
        let info: SelfInfo = serde_json::from_str(LOGIN_RESPONSE).unwrap();
        assert!(!info.jwttoken.is_empty());
        assert_eq!(info.s, "f23aa5ea52e95e6aaf50526bd345e7a5");
        let (authorization, cookie) =
            crate::session_headers(&info.jwttoken, &info.s, 2_000, 1_000);
        assert_eq!(authorization, format!("Bearer {}", info.jwttoken));
        assert_eq!(cookie, "AVS=f23aa5ea52e95e6aaf50526bd345e7a5");
        let (authorization, cookie) =
            crate::session_headers(&info.jwttoken, &info.s, 2_000, 2_000);
        assert_eq!(authorization, "");
        assert_eq!(cookie, "");
    }

    #[test]
    fn login_response_keeps_old_fname_and_string_numbers() {
        let info: SelfInfo = serde_json::from_str(
            r#"{"uid":1,"username":"old","fname":"昵称","coin":"3","album_favorites":"8","level":"2","nextLevelExp":"9","expPercent":"1.5","album_favorites_max":"4"}"#,
        )
        .unwrap();
        assert_eq!(info.fname, "昵称");
        assert_eq!(info.coin, 3);
        assert_eq!(info.album_favorites, 8);
        assert_eq!(info.level, 2);
        assert_eq!(info.next_level_exp, 9);
        assert!((info.exp_percent - 1.5).abs() < 0.0001);
        assert_eq!(info.album_favorites_max, 4);
    }
}
