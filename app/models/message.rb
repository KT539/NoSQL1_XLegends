class Message
  include Mongoid::Document
  include Mongoid::Timestamps
  field :content, type: String
  field :read_at, type: Time
  belongs_to :sender, class_name: 'User'
  belongs_to :receiver, class_name: 'User'

  validates :content, presence: true
end
