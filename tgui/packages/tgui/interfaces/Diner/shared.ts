import type { BooleanLike } from 'tgui-core/react';
import type { BackendState } from '../../events/types';
import type { DishAnimation, DishEffect } from '../DinerDish';
import type { RegisterData } from '../DinerRegister';
import type { SupplyData } from '../DinerSupply';

export type Account = {
  balance: number;
  can_manage: BooleanLike;
  signed_in: BooleanLike;
  manager_name: string | null;
};

export type Dish = {
  version: number;
  id: string;
  name: string;
  description: string;
  category?: string | null;
  effect?: DishEffect | null;
  price: number;
  image: string;
  animation?: DishAnimation | null;
  tower?: string | null;
  active: BooleanLike;
};

export type FlyerData = {
  kind: 'flyer';
  dishes: Dish[];
  phone_name: string | null;
  phone_number: string | null;
  phone_available: BooleanLike;
};

export type MenuData = {
  catalog_revision: number;
  can_print_flyer: BooleanLike;
  kind: 'menu';
  editor: BooleanLike;
  showcase: string[];
  barker: BooleanLike;
  limit: number;
  effects: { id: DishEffect; name: string; price: number }[];
  unlocked_effects: DishEffect[];
  dishes: Dish[];
  plastic: number;
};

export type DinerData = RegisterData | SupplyData | MenuData | FlyerData;
export type Act = BackendState<DinerData>['act'];

const numberFormat = new Intl.NumberFormat('ru-RU');

export function credits(amount: number) {
  return `${numberFormat.format(amount)}\u00a0кр.`;
}
