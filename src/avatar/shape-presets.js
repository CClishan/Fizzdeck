import geometry from './shape-presets.json';

const LABELS = {
  sphere: '圆球',
  cloud: '云朵',
  square: '方糖',
  sparkle: '闪光',
  clover: '四叶草',
  heartChubby: '胖心',
  starFlower: '花星',
  teardrop: '水滴',
  tablet: '药片',
  wedge: '楔形',
  house: '小屋',
  star6: '六角星',
  pebble: '鹅卵石',
  bean: '豆子',
  egg: '蛋',
  squircle: '圆角方',
  capsule: '胶囊',
  cylinder: '圆柱',
  hex: '六边形',
  gem: '宝石',
  crystal: '水晶',
  shield: '盾牌',
  dome: '穹顶',
  arch: '拱门',
  leaf: '叶子',
};

export const SHAPE_PRESETS = geometry.map((shape) => ({
  ...shape,
  label: LABELS[shape.id] || shape.id,
}));

export const SHAPE_BY_ID = Object.fromEntries(SHAPE_PRESETS.map((shape) => [shape.id, shape]));
