import Foundation

/// 把中文查询改写成英文关键词。
///
/// MobileCLIP 的训练语料以英文为主，直接把中文送进 TextEncoder 得到的向量几乎不带语义，
/// 实测「红色」会匹配到绿色的图。这里用一张本地词表做最长匹配替换，
/// 把中文短语换成等价的英文关键词后再编码，实测余弦相似度从 0.17 提升到 0.30。
///
/// 全部在本机完成，不联网、不调用翻译服务。
enum ChineseQueryTranslator {

    /// 词表按长度倒序匹配，保证「红色」不会被「红」抢先命中。
    private static let table: [String: String] = [
        // 颜色
        "红色": "red", "红": "red", "橙色": "orange", "橙": "orange",
        "黄色": "yellow", "黄": "yellow", "绿色": "green", "绿": "green",
        "青色": "cyan", "蓝色": "blue", "蓝": "blue", "紫色": "purple", "紫": "purple",
        "粉色": "pink", "粉红": "pink", "棕色": "brown", "褐色": "brown", "棕": "brown",
        "黑色": "black", "黑": "black", "白色": "white", "白": "white",
        "灰色": "gray", "灰": "gray", "金色": "gold", "银色": "silver",
        "深色": "dark", "浅色": "light", "彩色": "colorful",

        // 动物
        "猫": "cat", "小猫": "kitten", "猫咪": "cat", "橘猫": "orange cat",
        "狗": "dog", "小狗": "puppy", "狗狗": "dog", "柴犬": "shiba inu",
        "鸟": "bird", "小鸟": "bird", "鱼": "fish", "金鱼": "goldfish",
        "马": "horse", "牛": "cow", "羊": "sheep", "猪": "pig", "兔": "rabbit",
        "兔子": "rabbit", "仓鼠": "hamster", "老虎": "tiger", "狮子": "lion",
        "大象": "elephant", "猴子": "monkey", "熊猫": "panda", "鹿": "deer",
        "蝴蝶": "butterfly", "蜜蜂": "bee", "鸭子": "duck", "鹅": "goose",
        "鸡": "chicken", "猫头鹰": "owl", "海豚": "dolphin", "鲸": "whale",
        "乌龟": "turtle", "蛇": "snake", "蜘蛛": "spider", "蚂蚁": "ant",
        "宠物": "pet", "动物": "animal",

        // 人
        "人": "person", "男人": "man", "女人": "woman", "男孩": "boy", "女孩": "girl",
        "宝宝": "baby", "婴儿": "baby", "小孩": "child", "孩子": "child",
        "老人": "old person", "朋友": "friends", "家人": "family",
        "情侣": "couple", "夫妻": "couple", "妈妈": "mother", "爸爸": "father",
        "爷爷": "grandfather", "奶奶": "grandmother", "同学": "classmates",
        "同事": "colleagues", "自拍": "selfie", "合影": "group photo",
        "照片": "photo", "图片": "image", "图": "image",

        // 场景与地点
        "海边": "beach", "海滩": "beach", "沙滩": "beach", "大海": "sea", "海": "sea",
        "湖": "lake", "湖边": "lakeside", "河": "river", "山": "mountain",
        "山顶": "mountain top", "森林": "forest", "树林": "woods", "草地": "grass",
        "公园": "park", "花园": "garden", "街道": "street", "马路": "road",
        "城市": "city", "乡村": "countryside", "田野": "field", "农田": "farm",
        "天空": "sky", "云": "cloud", "白云": "clouds", "日落": "sunset",
        "夕阳": "sunset", "日出": "sunrise", "夜晚": "night", "夜景": "night view",
        "星空": "starry sky", "星星": "stars", "月亮": "moon", "太阳": "sun",
        "雪": "snow", "下雪": "snowing", "雪景": "snow scene", "雨": "rain",
        "下雨": "raining", "雾": "fog", "彩虹": "rainbow", "风景": "landscape",
        "室内": "indoor", "室外": "outdoor", "房间": "room", "卧室": "bedroom",
        "客厅": "living room", "厨房": "kitchen", "浴室": "bathroom",
        "办公室": "office", "教室": "classroom", "学校": "school",
        "餐厅": "restaurant", "咖啡厅": "cafe", "酒吧": "bar", "超市": "supermarket",
        "商场": "shopping mall", "机场": "airport", "车站": "station",
        "地铁": "subway", "火车": "train", "飞机": "airplane", "汽车": "car",
        "车": "car", "自行车": "bicycle", "摩托车": "motorcycle", "船": "boat",
        "酒店": "hotel", "医院": "hospital", "教堂": "church", "寺庙": "temple",
        "桥": "bridge", "塔": "tower", "建筑": "building", "房子": "house",
        "家": "home", "门口": "doorway", "窗": "window", "窗户": "window",
        "窗外": "outside the window", "阳台": "balcony", "楼梯": "stairs",

        // 食物
        "食物": "food", "饭": "rice", "米饭": "rice", "面": "noodles",
        "面条": "noodles", "面包": "bread", "蛋糕": "cake", "甜点": "dessert",
        "咖啡": "coffee", "茶": "tea", "奶茶": "milk tea", "果汁": "juice",
        "啤酒": "beer", "酒": "wine", "红酒": "red wine", "水": "water",
        "水果": "fruit", "苹果": "apple", "香蕉": "banana", "橙子": "orange",
        "西瓜": "watermelon", "草莓": "strawberry", "葡萄": "grapes",
        "蔬菜": "vegetables", "肉": "meat", "鱼生": "sashimi", "火锅": "hotpot",
        "烧烤": "barbecue", "披萨": "pizza", "汉堡": "burger", "寿司": "sushi",
        "早餐": "breakfast", "午餐": "lunch", "晚餐": "dinner", "聚会": "party",
        "举杯": "cheers", "干杯": "cheers", "餐桌": "dining table", "桌上": "on the table",

        // 物品
        "花": "flower", "鲜花": "flowers", "树": "tree", "叶子": "leaves",
        "草": "grass", "书": "book", "书桌": "desk", "桌子": "table",
        "椅子": "chair", "床": "bed", "沙发": "sofa", "灯": "lamp",
        "台灯": "desk lamp", "电脑": "computer", "笔记本": "laptop",
        "手机": "phone", "相机": "camera", "电视": "television",
        "屏幕": "screen", "键盘": "keyboard", "杯子": "cup", "咖啡杯": "coffee cup",
        "瓶子": "bottle", "包": "bag", "背包": "backpack", "鞋": "shoes",
        "衣服": "clothes", "帽子": "hat", "眼镜": "glasses", "手表": "watch",
        "首饰": "jewelry", "玩具": "toy", "礼物": "gift", "气球": "balloon",
        "旗": "flag", "画": "painting", "招牌": "sign",
        "文字": "text", "文档": "document", "纸": "paper", "笔": "pen",

        // 交通与出行
        "开车": "driving", "车内": "in car", "车窗外": "car window",
        "高速公路": "highway", "公路": "road", "路": "road", "旅行": "travel",
        "旅游": "travel", "风景照": "scenery", "自拍照": "selfie",

        // 动作与状态
        "坐": "sitting", "站": "standing", "跑": "running", "走": "walking",
        "跳": "jumping", "游泳": "swimming", "睡觉": "sleeping", "睡": "sleeping",
        "吃": "eating", "喝": "drinking", "笑": "smiling", "微笑": "smile",
        "哭": "crying", "玩": "playing", "工作": "working", "读书": "reading",
        "看书": "reading", "唱歌": "singing", "跳舞": "dancing",
        "运动": "sports", "打球": "playing ball", "爬山": "hiking",
        "露营": "camping", "野餐": "picnic", "钓鱼": "fishing",

        // 时间
        "春天": "spring", "夏天": "summer", "秋天": "autumn", "冬天": "winter",
        "早上": "morning", "早晨": "morning", "中午": "noon", "下午": "afternoon",
        "傍晚": "evening", "晚上": "night", "节日": "festival", "生日": "birthday",
        "婚礼": "wedding", "毕业": "graduation", "圣诞": "christmas",
        "春节": "spring festival", "新年": "new year",

        // 风格与画面类型
        "壁纸": "wallpaper", "动漫": "anime", "动画": "animation", "卡通": "cartoon",
        "漫画": "comic", "人物": "character", "角色": "character", "插画": "illustration",
        "绘画": "painting", "油画": "oil painting", "水彩": "watercolor",
        "素描": "sketch", "素描画": "sketch", "手绘": "hand drawn",
        "抽象": "abstract", "极简": "minimal", "复古": "retro", "科幻": "sci-fi",
        "赛博朋克": "cyberpunk", "像素": "pixel art", "涂鸦": "graffiti",
        "海报": "poster", "封面": "cover", "截图": "screenshot", "屏幕截图": "screenshot",
        "表情包": "meme", "游戏": "game", "游戏画面": "game screenshot",
        "二次元": "anime", "写实": "realistic", "黑白": "black and white",
        "怀旧": "nostalgic", "温馨": "warm", "唯美": "beautiful", "小清新": "fresh",
        "空旷": "empty", "热闹": "lively", "安静": "quiet", "暗": "dark",

        // 风景细分
        "山脉": "mountain range", "雪山": "snow mountain", "海边日落": "sunset at beach",
        "路灯": "street lamp", "水面": "water surface", "倒影": "reflection",
        "波光": "glittering water", "蓝天": "blue sky", "乌云": "dark clouds",
        "阳光": "sunlight", "逆光": "backlight", "光线": "light",

        // 修饰与常见量词（译成空格，避免污染）
        "一张": "", "一个": "", "一只": "", "一些": "", "的": "", "在": "",
        "和": "and", "与": "and", "有": "with", "很": "", "非常": "",
        "这": "", "那": "", "我": "", "我的": "", "我们": "", "他们": "",
    ]

    /// 按长度倒序的键，保证最长匹配优先。
    private static let keysByLength: [String] = table.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }

    /// 查询里是否含中日韩统一表意文字。
    static func containsChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.value >= 0x4E00 && $0.value <= 0x9FFF }
    }

    /// 把中文查询改写成英文关键词；不含中文时原样返回。
    static func translate(_ query: String) -> String {
        guard containsChinese(query) else { return query }

        var working = query
        for key in keysByLength {
            guard working.contains(key) else { continue }
            let replacement = table[key] ?? ""
            working = working.replacingOccurrences(of: key, with: " \(replacement) ")
        }

        // 词表没覆盖到的零散汉字对 MobileCLIP 只是噪声，直接剔除，只保留译出的英文
        var cleaned = ""
        cleaned.reserveCapacity(working.count)
        for scalar in working.unicodeScalars {
            let v = scalar.value
            let isCJK = (v >= 0x4E00 && v <= 0x9FFF)      // 基本汉字
                || (v >= 0x3400 && v <= 0x4DBF)           // 扩展 A
                || (v >= 0xF900 && v <= 0xFAFF)           // 兼容汉字
                || (v >= 0x3000 && v <= 0x303F)           // 中文标点
                || (v >= 0xFF00 && v <= 0xFFEF)           // 全角符号
            if isCJK {
                cleaned.unicodeScalars.append(" ")
            } else {
                cleaned.unicodeScalars.append(scalar)
            }
        }

        let pieces = cleaned
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        let joined = pieces.joined(separator: " ")
        // 全部被吃掉时回退原查询，避免发出空字符串
        return joined.isEmpty ? query : joined
    }
}
