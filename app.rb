require 'bundler/setup'
Bundler.require
require 'sinatra/reloader' if development?
require './models.rb'
require 'httparty'
require 'json'
require 'dotenv/load'

enable :sessions

API_KEY = ENV['API_KEY']
MODEL    = 'models/gemini-2.5-flash-lite'
ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/#{MODEL}:generateContent?key=#{API_KEY}"
url = "https://generativelanguage.googleapis.com/v1beta/models?key=#{API_KEY}"
LOCATIONS = [
  { id: 1, name: "渋谷" },
  { id: 2, name: "新宿" },
  { id: 3, name: "池袋" },
  { id: 4, name: "銀座" },
  { id: 5, name: "青山" },
  { id: 6, name: "秋葉原" }
]

GENRES = [
  { id: 1, name: "イタリアン" },
  { id: 2, name: "フレンチ" },
  { id: 3, name: "メキシカン" },
  { id: 4, name: "カフェ" },
  { id: 5, name: "寿司" },
  { id: 6, name: "定食屋" },
  { id: 7, name: "ラーメン" }
]

# begin
#   # GET リクエスト（SSL検証オフ）
#   response = HTTParty.get(url, verify: false)

#   if response.code == 200
#     parsed = JSON.parse(response.body)
#     puts JSON.pretty_generate(parsed)
#   else
#     puts "Error: #{response.code}"
#     puts response.body
#   end
# rescue OpenSSL::SSL::SSLError => e
#   puts "SSL Error: #{e.message}"
# rescue StandardError => e
#   puts "Other Error: #{e.message}"
# end
before do
  @user = User.find(session[:user_id]) if session[:user_id] #layout.erbでエラー起きるからこれやる
end
get '/' do
  #Restaurant.delete_all
  if session[:user_id]  
    @user = User.find(session[:user_id])
    @restaurants = Restaurant.all
    erb :index  
  else
    erb :signin  
  end
end
post '/search' do
  question = params[:question]

  # 「その他」の入力があれば優先
  location_name = if params[:location_id] == 'other' && params[:custom_location].to_s.strip != ''
                    params[:custom_location]
                  else
                    LOCATIONS.find { |loc| loc[:id] == params[:location_id].to_i }[:name]
                  end

  genre_name = if params[:genre_id] == 'other' && params[:custom_genre].to_s.strip != ''
                 params[:custom_genre]
               else
                 GENRES.find { |g| g[:id] == params[:genre_id].to_i }[:name]
               end

  prompt = "あなたは値段1500円くらいで行けそうなレストラン紹介のエキスパートです。以下の条件に合うレストランを5件、JSON形式で出力してください。
条件:
- 場所: #{location_name}
- ジャンル: #{genre_name}
出力形式は以下のJSON配列の形式に従うこと:
[
  {
    \"name\": \"レストラン名\",
    \"location\": \"場所\",
    \"genre\": \"ジャンル名\",
    \"description\": \"おすすめポイントや特徴を簡潔に1〜2文で\"
  }
] 必ずJSON形式のみで出力してください。他の文章は出力しないでください。```、```のようなマークダウンは絶対に削除してください。純粋なJSONのみを出力してください"

  body = { contents: [{ parts: [{ text: prompt }] }] }

  begin
    response = HTTParty.post(
      ENDPOINT,
      headers: { 'Content-Type' => 'application/json' },
      body: body.to_json,
      verify: false
    )

    if response.code == 200
      parsed = JSON.parse(response.body)
      text = parsed["candidates"]&.first&.dig("content", "parts")&.first&.dig("text") || "No response"
      text = text.gsub(/```/, '').strip

      @restaurants = JSON.parse(text)
      @question = question
      @answer = text
      erb :search
    else
      status response.code
      return "Error: #{response.code} - #{response.body}"
    end

  rescue StandardError => e
    status 500
    return "Request failed: #{e.message}"
  end
end


get '/signin' do
  erb :signin
end
get '/signup' do
  erb :signup
end
post '/signout' do
  session.clear
  redirect '/signin'
end
post '/signin' do
  user = User.find_by(name: params[:name])
  if user && user.authenticate(params[:password])
    session[:user_id] = user.id
    puts 'ログイン成功'
    redirect '/'
  else
    puts 'しっぱい'
    redirect '/signin'
  end
end

post '/signup' do
  user = User.create(name: params[:name],password: params[:password])
  if user.persisted?
    puts "ok"
    session[:user_id] = user.id
    redirect '/'
  else
    redirect '/signup'
  end
end
get '/search' do
  redirect '/signin' unless session[:user_id]
  @user = User.find(session[:user_id])
  erb :search
end
post '/favorites' do
  redirect '/signin' unless session[:user_id]

  user = User.find(session[:user_id])

  # まずレストランを探す or 作る
  restaurant = Restaurant.find_or_create_by(
    name: params[:name],
    location: params[:location],
    genre: params[:genre] ,
    description: params[:description]
  )

  # ユーザーに紐付けてお気に入り登録
  Favorite.create(user_id: user.id,restaurant_id: restaurant.id)

  redirect '/'
end
get '/restaurant/:id' do
  redirect '/signin' unless session[:user_id]
  @user = User.find(session[:user_id])
  begin
    @restaurant = Restaurant.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect '/'  # 存在しないユーザーはトップページへ
  end
  @likepeople = @restaurant.users.distinct
  erb :show
end
patch "/restaurant/:id" do
    restaurant = Restaurant.find(params[:id])
    restaurant.update(name: params[:name], description: params[:description])
    redirect "/"
end
get '/restaurant/:id/edit' do
  redirect '/signin' unless session[:user_id]
  begin
    @restaurant = Restaurant.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect '/'  # 存在しないユーザーはトップページへ
  end
  
  erb :edit
end

get '/user/:id' do
  redirect '/signin' unless session[:user_id]
  begin
    @user = User.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect '/'  # 存在しないユーザーはトップページへ
  end
  @restaurants = @user.restaurants.distinct # has_many :through で取得
  erb :user_show
end
get '/des' do
  erb :des
end