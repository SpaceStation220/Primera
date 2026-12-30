import { type Antagonist, Category } from '../base';
import Vampire from './vampire';

const VampireLatejoin: Antagonist = {
  key: 'vampirelatejoin',
  banKey: Vampire.key,
  name: Vampire.name,
  description: [
    'Вы можете стать вампиром при прибытии на станцию после начала смены.',
    ...Vampire.description,
  ],
  category: Category.Latejoin,
};

export default VampireLatejoin;
