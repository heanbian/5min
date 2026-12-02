/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Native 如厕小知识：目录分组 + 文章正文（仅供习惯提醒，无外链）。
 */

/** @typedef {{ heading: string, paragraphs: string[] }} KnowledgeSection */
/** @typedef {{ slug: string, titleKey: string, lede: string, sections: KnowledgeSection[] }} KnowledgeArticle */
/** @typedef {{ id: string, titleKey: string, slugs: string[] }} KnowledgeGroup */

const GROUPS = [
  {
    id: 'understand',
    titleKey: 'knowledgeGroupUnderstand',
    slugs: ['why-5-minutes', 'phone-and-time', 'myths', 'watch-the-trend'],
  },
  {
    id: 'skills',
    titleKey: 'knowledgeGroupSkills',
    slugs: [
      'start-timer-first',
      'phone-aside',
      'short-scene-practice',
      'handwash-as-end',
      'stand-up-habit',
      'choose-reminder',
      'scene-beyond-toilet',
    ],
  },
  {
    id: 'boundary',
    titleKey: 'knowledgeGroupBoundary',
    slugs: ['when-to-see-doctor'],
  },
];

/** @type {Record<string, KnowledgeArticle>} */
const ARTICLES = {
  'why-5-minutes': {
    slug: 'why-5-minutes',
    titleKey: 'tipWhy5',
    lede: '公开资料中常见「单次如厕宜控制在约 5 分钟内」等表述。本产品将其用作可感知的时间锚点，帮助您留意是否久坐过久。',
    sections: [
      {
        heading: '时间锚点，而非医学标准',
        paragraphs: [
          '不同个体、不同场合所需时间并不相同。「约 5 分钟」并非统一的医学诊断标准，亦不构成诊疗建议。如厕计时器默认「如厕 · 5 分钟」，意在提供易于记忆与察觉的参照，并在到点时提醒您起身活动。',
          '您可随时切换其他场景或时长（例如 3 分钟、10 分钟），按自身节奏使用。',
        ],
      },
      {
        heading: '为何需要明确时长',
        paragraphs: [
          '在卫生间使用手机浏览信息或回复消息时，人们对时间的估计往往偏短，不知不觉延长静坐时间。将「大约 5 分钟」转化为可见的倒计时，有助于将模糊的「勿久坐过久」落实为可执行的习惯。',
        ],
      },
    ],
  },
  'phone-and-time': {
    slug: 'phone-and-time',
    titleKey: 'tipPhoneTime',
    lede: '短视频、即时通讯与新闻推送会不断提供新的刺激，主观感知的时长往往短于实际经过的时间。',
    sections: [
      {
        heading: '分心会缩短时间感',
        paragraphs: [
          '「再浏览一条内容」极易累积为十余分钟。如厕时身体本已相对静止，若同时长时间低头注视屏幕，更易忽略「应当起身」的信号。',
        ],
      },
      {
        heading: '计时提供外部参照',
        paragraphs: [
          '如厕计时器并不禁止使用手机，而是提供外部时间参照：开始计时后可查看剩余时间；结束后可通过振动、提示音或系统通知提醒起身。',
        ],
      },
    ],
  },
  myths: {
    slug: 'myths',
    titleKey: 'tipMyths',
    lede: '关于如厕时长，常见一些容易引起误解的说法。下面用简短澄清帮助建立合理预期。',
    sections: [
      {
        heading: '「约 5 分钟」是不是医学标准？',
        paragraphs: [
          '不是。公开资料中的「约 5 分钟」属于一般性表述，仅供参考。不同身体状况与场合所需时间不尽相同。本产品将其作为时间锚点，以便形成习惯，并不宣称其为统一的医学标准。',
        ],
      },
      {
        heading: '计时器能诊断健康问题吗？',
        paragraphs: [
          '不能。如厕计时器是端侧倒计时工具，用于感知时间并提醒起身。它不采集健康生理数据，不形成病历，亦不提供诊断或治疗。如有健康方面的疑问，请咨询专业医疗机构。',
        ],
      },
      {
        heading: '偶尔超时要紧张吗？',
        paragraphs: [
          '无需过度紧张。偶发超时较为常见，尤其在使用手机浏览信息时。产品统计与超时提示意在协助您观察趋势，而非制造焦虑。可将提醒作为下一次从容起身的信号，而非自我责备。',
        ],
      },
    ],
  },
  'watch-the-trend': {
    slug: 'watch-the-trend',
    titleKey: 'tipTrend',
    lede: '单次超时并不等于「失败」。更稳妥的做法是把提醒当作下一次从容起身的信号，把记录当作观察节奏的参照。',
    sections: [
      {
        heading: '看趋势，不盯单次',
        paragraphs: [
          '使用手机、会议间隙、匆忙外出，均可能导致单次超时。若每次均视为失败，则易停用计时器。近 14 日记录与超时画像更适合用来看整体节奏是否偏长。',
        ],
      },
      {
        heading: '趋势偏长时可以怎么做',
        paragraphs: [
          '可先以较短场景练习，或将手机放置稍远，减少无意识延长静坐的机会。上述内容仍属习惯观察，并非健康诊断。',
        ],
      },
    ],
  },
  'start-timer-first': {
    slug: 'start-timer-first',
    titleKey: 'tipStartFirst',
    lede: '当习惯停留在「是否开启计时」的犹豫时，往往已经落座。把启动计时变成进入卫生间后的前置步骤。',
    sections: [
      {
        heading: '固定顺序',
        paragraphs: [
          '建议顺序：进入卫生间 → 启动计时 → 再落座。这样计时不再依赖临时想起，而是成为固定前置动作。',
        ],
      },
    ],
  },
  'phone-aside': {
    slug: 'phone-aside',
    titleKey: 'tipPhoneAside',
    lede: '手机近在手边时，「再浏览一条」几乎无需额外付出。稍微增加取用成本，有助于打断连续使用的惯性。',
    sections: [
      {
        heading: '放置稍远',
        paragraphs: [
          '启动计时后，可将手机置于洗手台、门口搁架或衣袋以外的固定位置。若仍需用手机启动计时，可先点击「开始」，随即放置稍远。',
        ],
      },
    ],
  },
  'short-scene-practice': {
    slug: 'short-scene-practice',
    titleKey: 'tipShortScene',
    lede: '习惯的关键动作是「感知提醒 → 起身」，而不是一开始便拘泥于某一固定时长。',
    sections: [
      {
        heading: '从短到长',
        paragraphs: [
          '较短场景更便于在提醒响起时完成起身，亦有助于巩固成就感。可先以 2～3 分钟练习数日，待到点起身逐渐自然后，再回到「如厕 · 5 分钟」。',
        ],
      },
    ],
  },
  'handwash-as-end': {
    slug: 'handwash-as-end',
    titleKey: 'tipHandwash',
    lede: '计时结束时，行为惯性尚未打断；若下一步过于抽象，则容易继续静坐。',
    sections: [
      {
        heading: '用具体动作收尾',
        paragraphs: [
          '洗手、收拾手机、开门离开，都是具体动作，可将提醒衔接为离开卫生间的节奏。建议顺序：提醒 → 起身 → 洗手 → 离开。',
          '亦可在设置中开启「结束后仪式」，以简明三步引导收尾。',
        ],
      },
    ],
  },
  'stand-up-habit': {
    slug: 'stand-up-habit',
    titleKey: 'tipStandUp',
    lede: '不必将「结束」设计为复杂仪式。以同一「到点信号」触发同一简单反应，即可减少「再坐一会儿」的惯性。',
    sections: [
      {
        heading: '简单可重复',
        paragraphs: [
          '常见做法包括：起身、稍作伸展、离开卫生间。动作幅度请按自身情况选择；如有不适，请暂停。',
        ],
      },
    ],
  },
  'choose-reminder': {
    slug: 'choose-reminder',
    titleKey: 'tipReminder',
    lede: '提醒方式影响您对「到点」的感知。可按场景选择标准、安静或静默，并分别开关提示音与振动。',
    sections: [
      {
        heading: '提醒不到时',
        paragraphs: [
          '可依次核查：是否设为静默；系统是否拦截通知；是否开启静音、专注模式或严格省电。小程序端以后台能力限制为准，必要时可配合系统通知授权。',
        ],
      },
    ],
  },
  'scene-beyond-toilet': {
    slug: 'scene-beyond-toilet',
    titleKey: 'tipBeyond',
    lede: '如厕只是较易因使用手机而延长用时的场景之一。分组场景与自定义时长，可为其他易被延长的时间段设定边界。',
    sections: [
      {
        heading: '同一目标，不同场景',
        paragraphs: [
          '主页提供日常、烹饪、护肤、休息、学习、办公等分组场景；亦可添加自定义场景（约 1～90 分钟）。无论场景名称如何，目标大体一致：为一段易被延长的时间设定边界，并在结束时提醒您切换状态。',
        ],
      },
    ],
  },
  'when-to-see-doctor': {
    slug: 'when-to-see-doctor',
    titleKey: 'tipDoctor',
    lede: '本产品仅供习惯提醒，不能替代专业医疗判断。请勿将计时结果或超时次数作为病情判断依据。',
    sections: [
      {
        heading: '何时寻求专业帮助',
        paragraphs: [
          '若出现明显不适、症状持续或加重、对排便或日常活动造成显著影响，或本人及家属对此感到担忧，请及时咨询专业医疗机构。紧急情况请按当地急救渠道处理。',
          '本页不提供基于症状清单的自我诊断指引，以免延误诊治或造成误导。专业判断应以医疗卫生专业人员的意见为准。',
        ],
      },
      {
        heading: '习惯工具与医疗并行不悖',
        paragraphs: [
          '在遵循医师建议的生活安排之外，仍可将倒计时作为日常辅助工具——例如减少因使用手机而导致的无意久坐。二者不可相互替代。',
        ],
      },
    ],
  },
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
