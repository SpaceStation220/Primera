import { useState } from 'react';
import {
  BlockQuote,
  Box,
  Button,
  Dropdown,
  Flex,
  Input,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
  Table,
  Tabs,
  Tooltip,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Budget = {
  adjustment: number;
  available: number;
  reserved: number;
  spent: number;
};

type DynamicConfig = Record<string, any>;

type typePath = string;

type Player = {
  key: string;
};

type PurchaseReport = RulesetType & {
  ref: string;
  state: string;
  charged: number;
  degraded: BooleanLike;
  selected_players: Player[];
  hidden: BooleanLike;
};

type RulesetType = {
  name: string;
  id: string;
  typepath: typePath;
  cost: number | null;
  forced: BooleanLike;
  admin_disabled: BooleanLike;
};

type Data = {
  current_tier?: {
    number: number;
    name: string;
  };
  budgets: Record<string, Budget>;
  budget_phase: 'opening' | 'live' | null;
  midround_rate: number | null;
  target_antag_ratio: number;
  last_tick_income: number | null;
  saving_for?: { ref: string; name: string; available: number; cost: number };
  full_config?: DynamicConfig;
  queued_purchases: PurchaseReport[];
  active_purchases: PurchaseReport[];
  completed_purchases: PurchaseReport[];
  all_rulesets: Record<string, RulesetType[]>;
  time_until_lights: number;
  time_until_heavies: number;
  time_until_latejoins: number;
  time_until_next_midround: number;
  time_until_next_latejoin: number;
  failed_latejoins: number;
  light_midround_chance: number;
  heavy_midround_chance: number;
  latejoin_chance: number;
  roundstarted: BooleanLike;
  config_even_enabled: BooleanLike;
  light_chance_maxxed: BooleanLike;
  heavy_chance_maxxed: BooleanLike;
  latejoin_chance_maxxed: BooleanLike;
  next_dynamic_tick: number;
  antag_events_enabled: BooleanLike;
  antag_tokens_enabled: BooleanLike;
};

function formatTime(seconds: number): string {
  seconds /= 10;
  if (seconds < 0) {
    return 'never';
  }
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const secs = Math.round(seconds % 60);

  return `${hours}h ${minutes}m ${secs}s`;
}

function getPlayerString(players: Player[]): string {
  if (players.length === 0) {
    return 'No one';
  } else if (players.length === 1) {
    return players[0].key;
  } else if (players.length === 2) {
    return `${players[0].key} and ${players[1].key}`;
  }
  let playerString = '';
  for (let i = 0; i < players.length; i++) {
    playerString += players[i].key;
    if (i < players.length - 1) {
      playerString += ', ';
    }
    if (i === players.length - 2) {
      playerString += 'and ';
    }
  }
  return playerString;
}

function readableRulesesetCategory(ruleset_category: string): string {
  // Replace underlines with spaces and auto-capitalize first letter of every word
  return ruleset_category
    .replace(/_/g, ' ')
    .split(' ')
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join(' ');
}

const SavingPlan = () => {
  const { act, data } = useBackend<Data>();
  const { budget_phase, saving_for } = data;
  if (!saving_for) {
    return null;
  }
  return (
    <LabeledList.Item label="Saving for">
      {saving_for.name} ({saving_for.available.toFixed(2)} / {saving_for.cost}{' '}
      including latejoin)
      <Button.Confirm
        ml={1}
        color="bad"
        disabled={budget_phase !== 'live'}
        onClick={() =>
          act('cancel_saving', { phase: budget_phase, ref: saving_for.ref })
        }
      >
        Cancel plan
      </Button.Confirm>
    </LabeledList.Item>
  );
};

const BudgetRow = (props: { pool: string; points: Budget }) => {
  const { pool, points } = props;
  const { act, data } = useBackend<Data>();
  const phase = data.budget_phase;
  const opening = phase === 'opening';
  const closed = !phase || (!opening && pool === 'roundstart');
  const [amount, setAmount] = useState('');
  const value = Number(amount);
  const valid = Number.isFinite(value) && value > 0;
  const balance = opening ? points.adjustment : points.available;
  const canSubtract = (opening && pool !== 'midround') || value <= balance;
  const adjust = (delta: number) => {
    act('adjust_budget', { pool, phase, delta });
    setAmount('');
  };

  return (
    <Table.Row>
      <Table.Cell bold>{readableRulesesetCategory(pool)}</Table.Cell>
      <Table.Cell textAlign="right">
        {opening && balance > 0 && '+'}
        {balance.toFixed(2)}
      </Table.Cell>
      {!opening && (
        <>
          <Table.Cell textAlign="right">
            {points.reserved.toFixed(2)}
          </Table.Cell>
          <Table.Cell textAlign="right">{points.spent.toFixed(2)}</Table.Cell>
        </>
      )}
      <Table.Cell textAlign="right" py={0.5}>
        {closed ? (
          <Box color="label">Closed</Box>
        ) : (
          <>
            <Input
              width="6em"
              placeholder="Points"
              value={amount}
              onChange={setAmount}
            />
            <Button ml={0.5} disabled={!valid} onClick={() => adjust(value)}>
              Add
            </Button>
            <Button
              disabled={!valid || !canSubtract}
              onClick={() => adjust(-value)}
            >
              Subtract
            </Button>
          </>
        )}
      </Table.Cell>
    </Table.Row>
  );
};

const IncomeSetting = (props: {
  setting: 'midround_rate' | 'target_antag_ratio';
}) => {
  const { setting } = props;
  const { data, act } = useBackend<Data>();
  const ratio = setting === 'target_antag_ratio';
  const [input, setInput] = useState('');
  const current = ratio ? data.target_antag_ratio * 100 : data.midround_rate;
  const value = Number(input);
  const valid =
    input.trim() !== '' &&
    Number.isFinite(value) &&
    value >= 0 &&
    (!ratio || value <= 100) &&
    value !== current;

  return (
    <LabeledList.Item
      label={ratio ? 'Target antagonist ratio' : 'Midround income rate'}
      buttons={
        <>
          <Input
            width="6em"
            value={input}
            placeholder={ratio ? '0–100%' : 'Rate'}
            disabled={!data.budget_phase}
            onChange={setInput}
          />
          <Button
            ml={0.5}
            disabled={!data.budget_phase || !valid}
            onClick={() => {
              act('set_income_setting', {
                phase: data.budget_phase,
                setting,
                value: ratio ? value / 100 : value,
              });
              setInput('');
            }}
          >
            Apply
          </Button>
        </>
      }
    >
      {current == null
        ? 'Determined by tier'
        : `${Number(current.toPrecision(6))}${ratio ? '%' : ' pts / crew / min'}`}
    </LabeledList.Item>
  );
};

const BudgetPanel = () => {
  const { data } = useBackend<Data>();
  const { budgets, budget_phase, last_tick_income } = data;
  const opening = budget_phase === 'opening';
  const inDebt = !opening && budgets.midround.available < 0;
  return (
    <>
      <Section title={opening ? 'Opening adjustments' : 'Budget pools'}>
        {!budget_phase && (
          <NoticeBox>Budget changes are unavailable.</NoticeBox>
        )}
        <Table>
          <Table.Row header>
            <Table.Cell>Pool</Table.Cell>
            <Table.Cell textAlign="right">
              {opening ? 'Adjustment' : 'Available'}
            </Table.Cell>
            {!opening && (
              <>
                <Table.Cell textAlign="right">Reserved</Table.Cell>
                <Table.Cell textAlign="right">Spent</Table.Cell>
              </>
            )}
            <Table.Cell textAlign="right">Adjust points</Table.Cell>
          </Table.Row>
          {Object.entries(budgets).map(([pool, points]) => (
            <BudgetRow key={pool} pool={pool} points={points} />
          ))}
        </Table>
        <Box color="label" my={1}>
          {opening
            ? 'Changes apply after the opening split. No pool can start below zero.'
            : inDebt
              ? 'New latejoin and midround points repay the negative midround balance first.'
              : 'Only available points can be removed. Reserved points stay committed.'}
        </Box>
        <LabeledList>
          <SavingPlan key={data.saving_for?.ref} />
        </LabeledList>
      </Section>
      <Section title="Midround income">
        <LabeledList>
          <IncomeSetting setting="midround_rate" />
          <IncomeSetting setting="target_antag_ratio" />
          {last_tick_income != null && (
            <LabeledList.Item label="Last effective income">
              {last_tick_income.toFixed(3)} pts / tick
            </LabeledList.Item>
          )}
        </LabeledList>
        <Box color="label" mt={1}>
          The tier sets the base rate and budget multiplier. Security staffing
          scales income, which rises when living antagonist strength falls below
          the target. Overrides last this round only.
        </Box>
      </Section>
    </>
  );
};

const StatusPanel = () => {
  const { data, act } = useBackend<Data>();
  const {
    current_tier,
    budgets,
    saving_for,
    time_until_lights,
    time_until_heavies,
    time_until_latejoins,
    time_until_next_midround,
    time_until_next_latejoin,
    failed_latejoins,
    light_midround_chance,
    heavy_midround_chance,
    latejoin_chance,
    roundstarted,
    light_chance_maxxed,
    heavy_chance_maxxed,
    latejoin_chance_maxxed,
    next_dynamic_tick,
  } = data;

  if (!current_tier) {
    return (
      <Section fill>
        <LabeledList>
          <LabeledList.Item label="Current Tier">
            <Button onClick={() => act('set_tier')}>(Click to set)</Button>
          </LabeledList.Item>
        </LabeledList>
      </Section>
    );
  }

  return (
    <Section fill>
      <LabeledList>
        <LabeledList.Item label="Current Tier">
          <Box>
            <b>{current_tier.number}</b> ({current_tier.name})
          </Box>
          {!roundstarted && (
            <Button ml={1} onClick={() => act('set_tier')}>
              (Change)
            </Button>
          )}
        </LabeledList.Item>
        {Object.entries(budgets).map(([name, points]) => (
          <LabeledList.Item key={name} label={readableRulesesetCategory(name)}>
            {points.available.toFixed(2)} available /{' '}
            {points.reserved.toFixed(2)} reserved / {points.spent.toFixed(2)}{' '}
            spent
          </LabeledList.Item>
        ))}
        <SavingPlan key={saving_for?.ref} />
        {time_until_lights > 0 ? (
          <LabeledList.Item label="Light Midround Start">
            <Flex>
              <Flex.Item>
                <Box>{formatTime(time_until_lights)}</Box>
              </Flex.Item>
              <Flex.Item>
                <Button ml={1} onClick={() => act('light_start_now')}>
                  Start Now
                </Button>
              </Flex.Item>
            </Flex>
          </LabeledList.Item>
        ) : (
          <>
            <LabeledList.Item label="Light Midround Cooldown">
              <Flex>
                <Flex.Item>
                  <Box>
                    {time_until_next_midround > 0
                      ? formatTime(time_until_next_midround)
                      : `Next dynamic tick (${formatTime(next_dynamic_tick)})`}
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button
                    ml={1}
                    disabled={time_until_next_midround <= 0}
                    onClick={() => act('reset_midround_cooldown')}
                  >
                    Reset Cooldown
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
            <LabeledList.Item label="Light Midround Chance">
              <Flex>
                <Flex.Item>
                  <Box
                    inline
                    style={{
                      borderBottom: '2px dotted rgba(255, 255, 255, 0.8)',
                    }}
                  >
                    <Tooltip content="Chance of a light midround ruleset being selected on next dynamic tick">
                      {light_midround_chance}%
                    </Tooltip>
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button ml={1} onClick={() => act('max_light_chance')}>
                    {light_chance_maxxed ? 'Reset' : 'Set to 100%'}
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
          </>
        )}
        {time_until_heavies > 0 ? (
          <LabeledList.Item label="Heavy Midround Start">
            <Flex>
              <Flex.Item>
                <Box>{formatTime(time_until_heavies)}</Box>
              </Flex.Item>
              <Flex.Item>
                <Button ml={1} onClick={() => act('heavy_start_now')}>
                  Start Now
                </Button>
              </Flex.Item>
            </Flex>
          </LabeledList.Item>
        ) : (
          <>
            <LabeledList.Item label="Heavy Midround Cooldown">
              <Flex>
                <Flex.Item>
                  <Box>
                    {time_until_next_midround > 0
                      ? formatTime(time_until_next_midround)
                      : `Next dynamic tick (${formatTime(next_dynamic_tick)})`}
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button
                    ml={1}
                    disabled={time_until_next_midround <= 0}
                    onClick={() => act('reset_midround_cooldown')}
                  >
                    Reset Cooldown
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
            <LabeledList.Item label="Heavy Midround Chance">
              <Flex>
                <Flex.Item>
                  <Box
                    inline
                    style={{
                      borderBottom: '2px dotted rgba(255, 255, 255, 0.8)',
                    }}
                  >
                    <Tooltip content="Chance of a heavy midround ruleset being selected on next dynamic tick">
                      {heavy_midround_chance}%
                    </Tooltip>
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button ml={1} onClick={() => act('max_heavy_chance')}>
                    {heavy_chance_maxxed ? 'Reset' : 'Set to 100%'}
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
          </>
        )}
        {time_until_latejoins > 0 ? (
          <LabeledList.Item label="Latejoin Start">
            <Flex>
              <Flex.Item>
                <Box>{formatTime(time_until_latejoins)}</Box>
              </Flex.Item>
              <Flex.Item>
                <Button ml={1} onClick={() => act('latejoin_start_now')}>
                  Start Now
                </Button>
              </Flex.Item>
            </Flex>
          </LabeledList.Item>
        ) : (
          <>
            <LabeledList.Item label="Latejoin Cooldown">
              <Flex>
                <Flex.Item>
                  <Box>
                    {time_until_next_latejoin
                      ? formatTime(time_until_next_latejoin)
                      : 'Next latejoin'}
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button
                    ml={1}
                    disabled={time_until_next_latejoin <= 0}
                    onClick={() => act('reset_latejoin_cooldown')}
                  >
                    Reset Cooldown
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
            <LabeledList.Item label="Latejoin Chance">
              <Flex>
                <Flex.Item>
                  <Box
                    inline
                    style={{
                      borderBottom: '2px dotted rgba(255, 255, 255, 0.8)',
                    }}
                  >
                    <Tooltip
                      content="Chance the next person who joins the game will selected for a latejoin ruleset.
              Note this does not GUARANTEE a latejoin ruleset is ran - if it fails,
              the chance will increase for the next player who joins."
                    >
                      {latejoin_chance}% ({failed_latejoins} failed attempts)
                    </Tooltip>
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button ml={1} onClick={() => act('max_latejoin_chance')}>
                    {latejoin_chance_maxxed ? 'Reset' : 'Set to 100%'}
                  </Button>
                </Flex.Item>
              </Flex>
            </LabeledList.Item>
          </>
        )}
      </LabeledList>
    </Section>
  );
};

// This just reports the entire config
const ConfigPanel = () => {
  const { data } = useBackend<Data>();
  const { full_config = {} } = data;

  const configKeys = Object.keys(full_config);
  const [shownConfig, setShownConfig] = useState(configKeys[0]);
  // Config given to us is basically just a big json object
  // Future TODO make this a whole functional config editor

  if (configKeys.length === 0) {
    return (
      <NoticeBox>
        No config loaded - refer to repo defaults for reference.
      </NoticeBox>
    );
  }

  return (
    <Stack vertical fill>
      <Stack.Item>
        <NoticeBox>
          This shows the loaded configuration. The Budget tab shows this round’s
          adjustments and active income settings. Changes to tier configuration
          after roundstart have no effect.
        </NoticeBox>
      </Stack.Item>
      <Stack.Item>
        <Dropdown
          options={configKeys}
          selected={shownConfig}
          onSelected={(key) => setShownConfig(key)}
        />
      </Stack.Item>
      <Stack.Item height="180px">
        <Section fill scrollable>
          <LabeledList>
            {Object.entries(full_config[shownConfig]).map(
              ([config_name, config]) => (
                <LabeledList.Item key={config_name} label={config_name}>
                  <Box
                    style={{
                      wordBreak: 'break-all',
                      wordWrap: 'break-word',
                    }}
                  >
                    {JSON.stringify(config)}
                  </Box>
                </LabeledList.Item>
              ),
            )}
          </LabeledList>
        </Section>
      </Stack.Item>
    </Stack>
  );
};

// This is where you can see queued rulesets, active rulesets, and trigger new ones
const RulesetsPanel = () => {
  const { data, act } = useBackend<Data>();
  const {
    all_rulesets,
    queued_purchases,
    active_purchases,
    completed_purchases,
    roundstarted,
  } = data;

  const any_admin_disabled = Object.values(all_rulesets).some((ruleset_list) =>
    ruleset_list.some((ruleset) => ruleset.admin_disabled),
  );
  const all_admin_disabled = Object.values(all_rulesets).every((ruleset_list) =>
    ruleset_list.every((ruleset) => ruleset.admin_disabled),
  );

  const [searchText, setSearchText] = useState('');
  const searchFilter = createSearch(
    searchText,
    (ruleset: RulesetType) => ruleset.name,
  );

  return (
    <>
      <Stack fill height="33%">
        <Stack.Item grow>
          <Section fill scrollable title="Queued Rulesets">
            <Stack fill vertical>
              {queued_purchases.length === 0 ? (
                <Stack.Item grow>
                  <NoticeBox align="center">No rulesets queued.</NoticeBox>
                </Stack.Item>
              ) : (
                queued_purchases.map((ruleset) => (
                  <Stack.Item key={ruleset.ref}>
                    <Button
                      mr={0.5}
                      icon="times"
                      tooltip="Remove from queue"
                      onClick={() =>
                        act('remove_queued_ruleset', {
                          ref: ruleset.ref,
                        })
                      }
                    />
                    {ruleset.forced ? 'Force' : 'Plan'} · {ruleset.name} (
                    {ruleset.id})
                  </Stack.Item>
                ))
              )}
            </Stack>
          </Section>
        </Stack.Item>
        <Stack.Item grow>
          <Section fill scrollable title="Purchases in Progress">
            <Stack fill vertical>
              {active_purchases.length === 0 ? (
                <Stack.Item grow>
                  <NoticeBox align="center">
                    No purchases in progress.
                  </NoticeBox>
                </Stack.Item>
              ) : (
                active_purchases.map((purchase) => (
                  <Stack.Item key={purchase.ref}>
                    {purchase.id} · {purchase.state}
                    <BlockQuote>
                      Selected: {getPlayerString(purchase.selected_players)}
                    </BlockQuote>
                  </Stack.Item>
                ))
              )}
            </Stack>
          </Section>
        </Stack.Item>
        <Stack.Item grow>
          <Section fill scrollable title="Completed Purchases">
            <Stack fill vertical>
              {completed_purchases.length === 0 ? (
                <Stack.Item grow>
                  <NoticeBox align="center">No completed purchases.</NoticeBox>
                </Stack.Item>
              ) : (
                completed_purchases.map((ruleset) => (
                  <Stack.Item key={ruleset.ref}>
                    <Flex>
                      <Flex.Item
                        style={
                          ruleset.hidden
                            ? { textDecoration: 'line-through' }
                            : undefined
                        }
                      >
                        {ruleset.name} ({ruleset.id}) · {ruleset.charged} pts
                        {!!ruleset.degraded && (
                          <Box inline ml={1} color="bad">
                            Below team minimum
                          </Box>
                        )}
                      </Flex.Item>
                      <Flex.Item ml={1}>
                        <Button.Checkbox
                          checked={ruleset.hidden}
                          icon="times"
                          tooltip="If checked, this ruleset
                          will not show in the roundend report."
                          onClick={() =>
                            act('hide_ruleset', {
                              ref: ruleset.ref,
                            })
                          }
                        />
                      </Flex.Item>
                    </Flex>
                    <BlockQuote>
                      Selected: {getPlayerString(ruleset.selected_players)}
                    </BlockQuote>
                  </Stack.Item>
                ))
              )}
            </Stack>
          </Section>
        </Stack.Item>
      </Stack>
      <Stack.Item grow>
        <Section
          fill
          title="Available Rulesets"
          scrollable
          buttons={
            <>
              <Input
                placeholder="Search for ruleset..."
                onChange={setSearchText}
                expensive
                value={searchText}
              />
              <Button
                disabled={all_admin_disabled}
                onClick={() => act('disable_all')}
              >
                Disable All
              </Button>
              <Button
                disabled={!any_admin_disabled}
                onClick={() => act('enable_all')}
              >
                Enable All
              </Button>
            </>
          }
        >
          <Stack fill>
            {Object.entries(all_rulesets).map(
              ([ruleset_category, ruleset_list]) => (
                <Stack.Item key={ruleset_category} grow>
                  <Stack vertical>
                    <Stack.Item align="center">
                      <h4>{readableRulesesetCategory(ruleset_category)}</h4>
                    </Stack.Item>
                    {ruleset_list
                      .filter(searchFilter)
                      .sort((a, b) => (a.name > b.name ? 1 : -1))
                      .map((ruleset, index) => (
                        <Stack.Item key={ruleset.id}>
                          <Flex>
                            {['Plan', 'Force'].map((mode) => (
                              <Flex.Item key={mode}>
                                <Button
                                  color={mode === 'Force' ? 'bad' : undefined}
                                  disabled={
                                    (mode === 'Plan' && ruleset.cost === 0) ||
                                    (ruleset_category === 'roundstart'
                                      ? !!roundstarted
                                      : ruleset_category !== 'latejoin' &&
                                        !roundstarted)
                                  }
                                  tooltip={
                                    mode === 'Force'
                                      ? 'Bypass budget and scheduling'
                                      : 'Respect budget, eligibility and cooldowns'
                                  }
                                  onClick={() => {
                                    act(
                                      ruleset_category === 'roundstart' ||
                                        ruleset_category === 'latejoin'
                                        ? 'add_queued_ruleset'
                                        : 'execute_ruleset',
                                      {
                                        ruleset_type: ruleset.typepath,
                                        mode,
                                      },
                                    );
                                  }}
                                >
                                  {mode}
                                </Button>
                              </Flex.Item>
                            ))}
                            {(ruleset_category !== 'roundstart' ||
                              !roundstarted) && (
                              <Flex.Item>
                                <Button.Checkbox
                                  ml={0.5}
                                  tooltipPosition="right"
                                  tooltip="If checked, this ruleset
                                      will never run randomly."
                                  checked={ruleset.admin_disabled}
                                  color={
                                    ruleset.admin_disabled ? 'bad' : 'grey'
                                  }
                                  disabled={
                                    ruleset_category === 'roundstart' &&
                                    roundstarted
                                  }
                                  onClick={() =>
                                    act('disable_ruleset', {
                                      ruleset_type: ruleset.typepath,
                                    })
                                  }
                                />
                              </Flex.Item>
                            )}
                            <Flex.Item
                              style={{
                                borderBottom:
                                  '2px dotted rgba(255, 255, 255, 0.8)',
                              }}
                              ml={1}
                            >
                              <Tooltip content={`ID: ${ruleset.id}`}>
                                {ruleset.name} (
                                {ruleset.cost === null
                                  ? 'Per role'
                                  : ruleset.cost || 'Force only'}
                                )
                              </Tooltip>
                            </Flex.Item>
                          </Flex>
                        </Stack.Item>
                      ))}
                  </Stack>
                </Stack.Item>
              ),
            )}
          </Stack>
        </Section>
      </Stack.Item>
    </>
  );
};

enum TABS {
  Status = 'Status',
  Budget = 'Budget',
  Rulesets = 'Rulesets',
  Config = 'Config',
}

export const DynamicAdmin = () => {
  const { act, data } = useBackend<Data>();
  const { config_even_enabled, antag_events_enabled, antag_tokens_enabled } =
    data;

  // disable config tab if config_even_enabled is false
  const tabs_filtered = Object.keys(TABS).filter(
    (tab) => tab !== TABS.Config || config_even_enabled,
  );

  const [currentTab, setCurrentTab] = useState(tabs_filtered[0]);

  let componentShown;

  switch (currentTab) {
    case TABS.Status:
      componentShown = <StatusPanel />;
      break;
    case TABS.Budget:
      componentShown = <BudgetPanel key={data.budget_phase} />;
      break;
    case TABS.Config:
      componentShown = <ConfigPanel />;
      break;
    case TABS.Rulesets:
      componentShown = <RulesetsPanel />;
      break;
    default:
      componentShown = <StatusPanel />;
  }

  return (
    <Window
      title="Dynamic Admin Panel"
      buttons={
        <>
          <Button.Checkbox
            checked={antag_tokens_enabled}
            tooltip="Учитывать роли за токены в стартовом бюджете. При выключении заявки отменяются, токены сохраняются."
            onClick={() => act('toggle_antag_tokens')}
          >
            Антагонисты за антаг токены
          </Button.Checkbox>
          <Button.Checkbox
            checked={antag_events_enabled}
            tooltip="If checked, random events that spawn antags
                  or dynamic rulesets can trigger."
            onClick={() => act('toggle_antag_events')}
          >
            Antag Events
          </Button.Checkbox>
          <Button
            tooltip="Opens the Dynamic subsystem VV panel."
            onClick={() => act('dynamic_vv')}
          >
            VV
          </Button>
        </>
      }
      width={currentTab === TABS.Rulesets ? 800 : 600}
      height={currentTab === TABS.Rulesets ? 600 : 480}
    >
      <Window.Content>
        <Stack fill vertical>
          <Stack.Item>
            <Tabs>
              {tabs_filtered.map((tab) => (
                <Tabs.Tab
                  key={tab}
                  selected={currentTab === tab}
                  onClick={() => setCurrentTab(tab)}
                >
                  {tab}
                </Tabs.Tab>
              ))}
            </Tabs>
          </Stack.Item>
          {componentShown}
        </Stack>
      </Window.Content>
    </Window>
  );
};
