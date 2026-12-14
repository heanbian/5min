/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Native 如厕小知识：目录分组 + 文章正文（仅供习惯提醒，无外链）。
 * Catalog is inlined here (shared/*.json is export artifact, not loaded at runtime).
 */

/** @typedef {{ heading: string, paragraphs: string[] }} KnowledgeSection */
/** @typedef {{ slug: string, titleKey: string, lede: string, sections: KnowledgeSection[] }} KnowledgeArticle */
/** @typedef {{ id: string, titleKey: string, slugs: string[] }} KnowledgeGroup */

const GROUPS = [
  {
    "id": "understand",
    "titleKey": "knowledgeGroupUnderstand",
    "slugs": [
      "why-5-minutes",
      "phone-and-time",
      "myths",
      "watch-the-trend"
    ]
  },
  {
    "id": "skills",
    "titleKey": "knowledgeGroupSkills",
    "slugs": [
      "start-timer-first",
      "phone-aside",
      "short-scene-practice",
      "handwash-as-end",
      "stand-up-habit",
      "choose-reminder",
      "scene-beyond-toilet"
    ]
  },
  {
    "id": "stories",
    "titleKey": "knowledgeGroupStories",
    "slugs": [
      "story-ouyang-san-shang",
      "story-rome-cloaca",
      "story-harrington-flush",
      "story-zen-toilet",
      "story-harappa",
      "story-japan-toire"
    ]
  },
  {
    "id": "boundary",
    "titleKey": "knowledgeGroupBoundary",
    "slugs": [
      "when-to-see-doctor"
    ]
  }
];

/** @type {Record<string, KnowledgeArticle>} */
const ARTICLES = {
  "why-5-minutes": {
    "slug": "why-5-minutes",
    "titleKey": "tipWhy5",
    "lede": "公开资料中常见「单次如厕宜控制在约 5 分钟内」等表述。本产品将其用作可感知的时间锚点，帮助您留意是否久坐过久。",
    "sections": [
      {
        "heading": "时间锚点，而非医学标准",
        "paragraphs": [
          "不同个体、不同场合所需时间并不相同。「约 5 分钟」并非统一的医学诊断标准，亦不构成诊疗建议。如厕计时器默认「如厕 · 5 分钟」，意在提供易于记忆与察觉的参照，并在到点时提醒您起身活动。",
          "您可随时切换其他场景或时长（例如 3 分钟、10 分钟），按自身节奏使用。"
        ]
      },
      {
        "heading": "为何需要明确时长",
        "paragraphs": [
          "在卫生间使用手机浏览信息或回复消息时，人们对时间的估计往往偏短，不知不觉延长静坐时间。将「大约 5 分钟」转化为可见的倒计时，有助于将模糊的「勿久坐过久」落实为可执行的习惯。"
        ]
      }
    ]
  },
  "phone-and-time": {
    "slug": "phone-and-time",
    "titleKey": "tipPhoneTime",
    "lede": "短视频、即时通讯与新闻推送会不断提供新的刺激，主观感知的时长往往短于实际经过的时间。",
    "sections": [
      {
        "heading": "分心会缩短时间感",
        "paragraphs": [
          "「再浏览一条内容」极易累积为十余分钟。如厕时身体本已相对静止，若同时长时间低头注视屏幕，更易忽略「应当起身」的信号。"
        ]
      },
      {
        "heading": "计时提供外部参照",
        "paragraphs": [
          "如厕计时器并不禁止使用手机，而是提供外部时间参照：开始计时后可查看剩余时间；结束后可通过振动、提示音或系统通知提醒起身。"
        ]
      }
    ]
  },
  "myths": {
    "slug": "myths",
    "titleKey": "tipMyths",
    "lede": "关于如厕时长，常见一些容易引起误解的说法。下面用简短澄清帮助建立合理预期。",
    "sections": [
      {
        "heading": "「约 5 分钟」是不是医学标准？",
        "paragraphs": [
          "不是。公开资料中的「约 5 分钟」属于一般性表述，仅供参考。不同身体状况与场合所需时间不尽相同。本产品将其作为时间锚点，以便形成习惯，并不宣称其为统一的医学标准。"
        ]
      },
      {
        "heading": "计时器能诊断健康问题吗？",
        "paragraphs": [
          "不能。如厕计时器是端侧倒计时工具，用于感知时间并提醒起身。它不采集健康生理数据，不形成病历，亦不提供诊断或治疗。如有健康方面的疑问，请咨询专业医疗机构。"
        ]
      },
      {
        "heading": "偶尔超时要紧张吗？",
        "paragraphs": [
          "无需过度紧张。偶发超时较为常见，尤其在使用手机浏览信息时。产品统计与超时提示意在协助您观察趋势，而非制造焦虑。可将提醒作为下一次从容起身的信号，而非自我责备。"
        ]
      }
    ]
  },
  "watch-the-trend": {
    "slug": "watch-the-trend",
    "titleKey": "tipTrend",
    "lede": "单次超时并不等于「失败」。更稳妥的做法是把提醒当作下一次从容起身的信号，把记录当作观察节奏的参照。",
    "sections": [
      {
        "heading": "看趋势，不盯单次",
        "paragraphs": [
          "使用手机、会议间隙、匆忙外出，均可能导致单次超时。若每次均视为失败，则易停用计时器。近 14 日记录与超时画像更适合用来看整体节奏是否偏长。"
        ]
      },
      {
        "heading": "趋势偏长时可以怎么做",
        "paragraphs": [
          "可先以较短场景练习，或将手机放置稍远，减少无意识延长静坐的机会。上述内容仍属习惯观察，并非健康诊断。"
        ]
      }
    ]
  },
  "start-timer-first": {
    "slug": "start-timer-first",
    "titleKey": "tipStartFirst",
    "lede": "当习惯停留在「是否开启计时」的犹豫时，往往已经落座。把启动计时变成进入卫生间后的前置步骤。",
    "sections": [
      {
        "heading": "固定顺序",
        "paragraphs": [
          "建议顺序：进入卫生间 → 启动计时 → 再落座。这样计时不再依赖临时想起，而是成为固定前置动作。"
        ]
      }
    ]
  },
  "phone-aside": {
    "slug": "phone-aside",
    "titleKey": "tipPhoneAside",
    "lede": "手机近在手边时，「再浏览一条」几乎无需额外付出。稍微增加取用成本，有助于打断连续使用的惯性。",
    "sections": [
      {
        "heading": "放置稍远",
        "paragraphs": [
          "启动计时后，可将手机置于洗手台、门口搁架或衣袋以外的固定位置。若仍需用手机启动计时，可先点击「开始」，随即放置稍远。"
        ]
      }
    ]
  },
  "short-scene-practice": {
    "slug": "short-scene-practice",
    "titleKey": "tipShortScene",
    "lede": "习惯的关键动作是「感知提醒 → 起身」，而不是一开始便拘泥于某一固定时长。",
    "sections": [
      {
        "heading": "从短到长",
        "paragraphs": [
          "较短场景更便于在提醒响起时完成起身，亦有助于巩固成就感。可先以 2～3 分钟练习数日，待到点起身逐渐自然后，再回到「如厕 · 5 分钟」。"
        ]
      }
    ]
  },
  "handwash-as-end": {
    "slug": "handwash-as-end",
    "titleKey": "tipHandwash",
    "lede": "计时结束时，行为惯性尚未打断；若下一步过于抽象，则容易继续静坐。",
    "sections": [
      {
        "heading": "用具体动作收尾",
        "paragraphs": [
          "洗手、收拾手机、开门离开，都是具体动作，可将提醒衔接为离开卫生间的节奏。建议顺序：提醒 → 起身 → 洗手 → 离开。",
          "亦可在设置中开启「结束后仪式」，以简明三步引导收尾。"
        ]
      }
    ]
  },
  "stand-up-habit": {
    "slug": "stand-up-habit",
    "titleKey": "tipStandUp",
    "lede": "不必将「结束」设计为复杂仪式。以同一「到点信号」触发同一简单反应，即可减少「再坐一会儿」的惯性。",
    "sections": [
      {
        "heading": "简单可重复",
        "paragraphs": [
          "常见做法包括：起身、稍作伸展、离开卫生间。动作幅度请按自身情况选择；如有不适，请暂停。"
        ]
      }
    ]
  },
  "choose-reminder": {
    "slug": "choose-reminder",
    "titleKey": "tipReminder",
    "lede": "提醒方式影响您对「到点」的感知。可按场景选择标准、安静或静默，并分别开关提示音与振动。",
    "sections": [
      {
        "heading": "提醒不到时",
        "paragraphs": [
          "可依次核查：是否设为静默；系统是否拦截通知；是否开启静音、专注模式或严格省电。小程序端以后台能力限制为准，必要时可配合系统通知授权。"
        ]
      }
    ]
  },
  "scene-beyond-toilet": {
    "slug": "scene-beyond-toilet",
    "titleKey": "tipBeyond",
    "lede": "如厕只是较易因使用手机而延长用时的场景之一。分组场景与自定义时长，可为其他易被延长的时间段设定边界。",
    "sections": [
      {
        "heading": "同一目标，不同场景",
        "paragraphs": [
          "主页提供日常、烹饪、护肤、休息、学习、办公等分组场景；亦可添加自定义场景（约 1～90 分钟）。无论场景名称如何，目标大体一致：为一段易被延长的时间设定边界，并在结束时提醒您切换状态。"
        ]
      }
    ]
  },
  "when-to-see-doctor": {
    "slug": "when-to-see-doctor",
    "titleKey": "tipDoctor",
    "lede": "本产品仅供习惯提醒，不能替代专业医疗判断。请勿将计时结果或超时次数作为病情判断依据。",
    "sections": [
      {
        "heading": "何时寻求专业帮助",
        "paragraphs": [
          "若出现明显不适、症状持续或加重、对排便或日常活动造成显著影响，或本人及家属对此感到担忧，请及时咨询专业医疗机构。紧急情况请按当地急救渠道处理。",
          "本页不提供基于症状清单的自我诊断指引，以免延误诊治或造成误导。专业判断应以医疗卫生专业人员的意见为准。"
        ]
      },
      {
        "heading": "习惯工具与医疗并行不悖",
        "paragraphs": [
          "在遵循医师建议的生活安排之外，仍可将倒计时作为日常辅助工具——例如减少因使用手机而导致的无意久坐。二者不可相互替代。"
        ]
      }
    ]
  },
  "story-ouyang-san-shang": {
    "slug": "story-ouyang-san-shang",
    "titleKey": "tipStoryOuyang",
    "lede": "北宋文豪欧阳修曾说，平生文章多在「马上、枕上、厕上」构思而成。卫生间里那几分钟，未必只能交给手机。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "欧阳修在《归田录》中谈到自己的写作习惯：构思往往不在书桌前，而在骑马赶路、躺卧歇息，以及如厕的片刻。后人概括为「三上」。",
          "厕上无人打扰，耳目暂歇，思绪反而容易连缀成篇。于他而言，那不是浪费时间，而是难得的独处。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "我们常把如厕时间交给短视频与消息流，于是几分钟变得又长又空。欧阳修提醒我们：同一段安静，也可以用来整理一天、想清一件小事，或什么都不做，只是把心收回来。",
          "不是要求人人在厕上作文，而是意识到——短暂的独处，本身就有价值。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "下次如厕，不妨先启动计时，把手机稍稍放远。这几分钟，留给呼吸、回想，或仅仅是发呆。到点起身即可。",
          "相关小技能见「先将手机放置稍远」「为何常提及「约 5 分钟」」。"
        ]
      }
    ]
  },
  "story-rome-cloaca": {
    "slug": "story-rome-cloaca",
    "titleKey": "tipStoryRome",
    "lede": "罗马人夸耀神殿与广场，却把真正托起城市体面的工程埋在地下——克罗阿卡大下水道（Cloaca Maxima）。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "传说早在王政时代，罗马便开始修筑巨大的排污渠道，历经数百年扩建，成为古代世界最著名的城市排水系统之一。广场上的大理石再耀眼，若污秽无处可去，帝国的体面也会立刻崩塌。",
          "公共厕所以多座相连、流水冲刷闻名：那是工程，也是公共秩序——每个人都把「脏」交给系统，城市才得以干净地运转。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "文明往往不在旗帜与演说里，而在无人看见却人人受益的安排：排水、清洁、准时起身、不把公共空间当成无限拖延的私人角落。",
          "个人如厕习惯看似琐碎，却同样参与「看不见的秩序」——久坐刷手机，占的是自己的时间；把卫生间当客厅，影响的是与他人共享的空间节奏。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "把「约 5 分钟」当作对公共与私人节奏的小小敬意：办完该办的事，到点起身，把空间留给下一位——包括留给更好的自己。",
          "另见「起身活动的小习惯」。"
        ]
      }
    ]
  },
  "story-harrington-flush": {
    "slug": "story-harrington-flush",
    "titleKey": "tipStoryHarrington",
    "lede": "十六世纪末，英国朝臣约翰·哈林顿为女王伊丽莎白一世设计了一套冲水马桶。发明起初被当作笑话，后世却成了现代生活的标配。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "哈林顿在著作中详述用水箱冲刷污物的装置，并在里士满宫附近安装试用。当时宫廷与文人圈对此多有嘲讽：谈如厕，似乎有失体面。",
          "数百年后，冲水马桶进入千家万户。人们不再嘲笑「把脏事说清楚、把脏事做干净」，反而离不开这项发明。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "真正改变日常的，常常不是宏大叙事，而是对尴尬之事的认真对待。习惯改良也一样：承认自己容易久坐、愿意设一个小小的时间锚点，起初或许显得「小题大做」，坚持下来却能改写一天的节奏。",
          "被嘲笑过的认真，往往比体面的空谈更有力量。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "不必追求完美时长。先把「开始计时」变成固定动作——像当年那套装置一样，把模糊的意愿变成可见的机制。",
          "见「先启动计时再落座」。"
        ]
      }
    ]
  },
  "story-zen-toilet": {
    "slug": "story-zen-toilet",
    "titleKey": "tipStoryZen",
    "lede": "在许多禅寺与道场，打扫厕所不是「杂役惩罚」，而是一门功课：把最不起眼、最易生厌的地方，收拾得干干净净。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "禅林传统里，厕所有时被称为「东司」。行者负责清洗、换水、保持整洁；师父看重的，往往不是速度，而是心是否浮躁、手是否敷衍。",
          "传说有修行人因净厕至诚，反而在琐事里照见心念：厌恶、逃避、求快——都在一桶水、一块布上显露无遗。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "我们愿意把精力花在「看得见的成绩」上，却轻易放过卫生间里的拖延与涣散。禅寺净厕说的是另一面：对琐事认真，才是对生活认真。",
          "如厕时刷完又刷、到点不起，看似小事，实则是心在躲懒。起身、洗手、离开——把收尾做干净，也是一种日常里的「净厕」。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "提醒响起后，立刻起身洗手，把「结束」做成一个干净的动作，而不是再商量一次。",
          "见「以洗手作为结束动作」。"
        ]
      }
    ]
  },
  "story-harappa": {
    "slug": "story-harappa",
    "titleKey": "tipStoryHarappa",
    "lede": "约四千年前，印度河流域的哈拉帕、摩亨佐-达罗等古城，已出现与排水系统相连的私密厕间——远早于许多人口中的「现代卫生」。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "考古显示，这些城市街道方正、排水沟纵横，许多住宅内设有砖砌厕位，污水经管道汇入街渠。那不是宫殿专属，而是城市规划的一部分。",
          "当一座古城愿意为「排出去」投入工程，说明它已懂得：人的尊严，离不开对身体必要之事的妥善安置。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "我们容易把卫生想象成科技进步的赠品。哈拉帕提醒我们：真正的先进，是把每个人的基本体面放进公共设计。",
          "今天的「如厕计时」，当然不是考古意义上的工程，却共享同一精神：正视身体节奏，用一点小小的安排，护住时间与尊严，而不是假装这件事不存在、或无限延长它。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "把倒计时当作当代的「小管线」：看不见，却让节奏更顺。偶有超时也不必苛责，看趋势即可。",
          "见「关注趋势而非单次结果」。"
        ]
      }
    ]
  },
  "story-japan-toire": {
    "slug": "story-japan-toire",
    "titleKey": "tipStoryJapan",
    "lede": "在日本，公共厕所常以干净、细致著称。背后不只是清洁工，更是一种普遍默契：用过之后，尽量留给下一位一个体面的空间。",
    "sections": [
      {
        "heading": "故事",
        "paragraphs": [
          "从小被教导的细节很多：冲水、整理、不在卫生间内长时间占用、保持安静。车站与公园的厕所可以一尘不染，不是因为「从不使用」，而是因为使用者把礼貌写进了动作。",
          "世界厕所组织等倡议也常引用类似精神：厕所关乎公共卫生，也关乎对陌生人的尊重。"
        ]
      },
      {
        "heading": "寓意",
        "paragraphs": [
          "礼貌不一定要说出口。按时起身、洗手离开、不把私人娱乐无限延长到公共节奏里——这些都是无声的体谅。",
          "「离开时比来时更好一点」不只适用于空间，也适用于自己的状态：进来时心散着，出去时把节奏收一收。"
        ]
      },
      {
        "heading": "今日可试",
        "paragraphs": [
          "选一个不打扰他人的提醒方式，到点起身，洗手，把门边的小秩序留给下一位——也留给下一刻的自己。",
          "见「选择合适的提醒方式」「以洗手作为结束动作」。"
        ]
      }
    ]
  }
};

function listGroups() {
  return GROUPS.slice();
}

function listArticles() {
  return Object.keys(ARTICLES).map((slug) => ARTICLES[slug]);
}

function getArticle(slug) {
  const id = String(slug || '');
  return ARTICLES[id] || null;
}

function relatedSlugs(slug, limit = 3) {
  const article = getArticle(slug);
  if (!article) return [];
  const group = GROUPS.find((g) => g.slugs.includes(article.slug));
  const pool = (group ? group.slugs : Object.keys(ARTICLES)).filter(
    (s) => s !== article.slug,
  );
  return pool.slice(0, Math.max(0, limit));
}

module.exports = {
  GROUPS,
  ARTICLES,
  listGroups,
  listArticles,
  getArticle,
  relatedSlugs,
};
